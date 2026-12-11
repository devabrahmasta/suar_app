import os
import gradio as gr
import numpy as np
from fastapi import FastAPI, HTTPException, Header, status, Depends
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
from typing import List, Optional

from openquake.hazardlib.gsim.boore_2014 import BooreEtAl2014
from openquake.hazardlib.gsim.abrahamson_2015 import AbrahamsonEtAl2015SInter, AbrahamsonEtAl2015SSlab
from openquake.hazardlib.contexts import RuptureContext
from openquake.hazardlib.imt import PGA

app = FastAPI(title="SUAR EWS OpenQuake Hazard Microservice")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)

try:
    from dotenv import load_dotenv
    load_dotenv()
except ImportError:
    pass

API_KEY = os.getenv("OPENQUAKE_API_KEY")
ALLOW_UNAUTHENTICATED = os.getenv("ALLOW_UNAUTHENTICATED_OPENQUAKE", "false").lower() == "true"

async def verify_api_key(x_api_key: Optional[str] = Header(None)):
    # Fail closed unless unauthenticated local development is explicitly enabled.
    if not API_KEY:
        if ALLOW_UNAUTHENTICATED:
            return
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="OPENQUAKE_API_KEY is not configured on the server"
        )
    if not x_api_key or x_api_key != API_KEY:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or missing API Key (X-API-Key header required)"
        )

class EqParams(BaseModel):
    magnitude: float
    depth: float
    latitude: float
    longitude: float
    wilayah: Optional[str] = "Epicenter"
    potensi: Optional[str] = "Unspecified"
    region: Optional[str] = None
    slab2_depth: Optional[float] = None
    slab2_unc: Optional[float] = None

class UserCoordinate(BaseModel):
    deviceId: str
    latitude: float
    longitude: float
    vs30: float

class HazardRequest(BaseModel):
    eq_params: Optional[EqParams] = None
    earthquake: Optional[EqParams] = None
    users: Optional[List[UserCoordinate]] = None
    devices: Optional[List[UserCoordinate]] = None

class HazardResponseItem(BaseModel):
    deviceId: str
    pga: float
    mmi: float

def haversine_vectorized(lon1: float, lat1: float, lon2: np.ndarray, lat2: np.ndarray) -> np.ndarray:
    """
    Computes Joyner-Boore epicentral distance (horizontal distance) in km using Haversine formula.
    """
    R_earth = 6371.0  # Earth radius in km
    dlat = np.radians(lat2 - lat1)
    dlon = np.radians(lon2 - lon1)
    a = (np.sin(dlat / 2.0)**2 + 
         np.cos(np.radians(lat1)) * np.cos(np.radians(lat2)) * np.sin(dlon / 2.0)**2)
    c = 2.0 * np.arctan2(np.sqrt(a), np.sqrt(1.0 - a))
    return R_earth * c

@app.get("/health")
def health_check():
    """
    Unsecured keep-alive endpoint used to check health and prevent cold starts.
    """
    return {"status": "ok", "message": "SUAR OpenQuake microservice is running"}

@app.post("/calculate-hazard", response_model=List[HazardResponseItem], dependencies=[Depends(verify_api_key)])
def calculate_hazard(request: HazardRequest):
    # Accept both eq_params/users and earthquake/devices payload conventions.
    eq = request.eq_params or request.earthquake
    users = request.users or request.devices

    if not users or not eq:
        return []

    magnitude = eq.magnitude
    depth = eq.depth
    lat_eq = eq.latitude
    lon_eq = eq.longitude
    slab2_depth = eq.slab2_depth
    slab2_unc = eq.slab2_unc
    region_passed = eq.region

    if region_passed and region_passed in ["shallow_crustal", "crustal"]:
        region = "crustal"
    elif region_passed and region_passed in ["subduction_interface", "interface"]:
        region = "interface"
    elif region_passed and region_passed in ["subduction_intraslab", "intraslab"]:
        region = "intraslab"
    elif slab2_depth is not None and not np.isnan(slab2_depth):
        d_slab = abs(slab2_depth)
        sigma = slab2_unc if (slab2_unc is not None and not np.isnan(slab2_unc)) else 15.0
        
        if depth < d_slab - sigma:
            region = "crustal"
        elif abs(depth - d_slab) <= sigma:
            region = "interface"
        else:
            region = "intraslab"
    else:
        if depth < 30.0:
            region = "crustal"
        elif 30.0 <= depth <= 60.0:
            region = "interface"
        else:
            region = "intraslab"

    if region == "crustal":
        gsim = BooreEtAl2014()
    elif region == "interface":
        gsim = AbrahamsonEtAl2015SInter()
    else:
        gsim = AbrahamsonEtAl2015SSlab()

    lons_user = np.array([u.longitude for u in users])
    lats_user = np.array([u.latitude for u in users])
    vs30s = np.array([u.vs30 for u in users])

    rjb = haversine_vectorized(lon_eq, lat_eq, lons_user, lats_user)

    ctx = RuptureContext()
    ctx.mag = magnitude
    ctx.vs30 = vs30s

    if region == "crustal":
        ctx.rake = 90.0  # Default reverse faulting for shallow crustal GMPE
        ctx.rjb = rjb
    elif region == "interface":
        ctx.backarc = np.zeros_like(vs30s, dtype=bool)
        # Approximate rupture distance with hypocentral distance
        ctx.rrup = np.sqrt(rjb**2 + depth**2)
    else:
        ctx.backarc = np.zeros_like(vs30s, dtype=bool)
        ctx.hypo_depth = depth
        ctx.rhypo = np.sqrt(rjb**2 + depth**2)

    imt = PGA()
    num_sites = len(vs30s)
    mean = np.zeros((1, num_sites))
    sig = np.zeros((1, num_sites))
    tau = np.zeros((1, num_sites))
    phi = np.zeros((1, num_sites))

    gsim.compute(ctx, [imt], mean, sig, tau, phi)

    # OpenQuake returns mean as ln(PGA in g); clamp floor before log10 to avoid -inf.
    pga_g = np.exp(mean[0])
    pga_gal = np.maximum(pga_g * 980.665, 1e-12)

    # Wald et al. (1999) MMI conversion; clamp to valid MMI bounds [1.0, 12.0]
    mmis = 3.66 * np.log10(pga_gal) - 1.66
    mmis = np.clip(mmis, 1.0, 12.0)

    results = []
    for i, user in enumerate(users):
        results.append(HazardResponseItem(
            deviceId=user.deviceId,
            pga=float(pga_g[i]),
            mmi=float(mmis[i])
        ))

    return results

with gr.Blocks(title="SUAR EWS OpenQuake Microservice") as demo:
    gr.Markdown("# 🌋 SUAR EWS OpenQuake Hazard Microservice")
    gr.Markdown("Stateless Python FastAPI microservice for high-precision seismic ground motion calculation.")
    gr.Markdown("### Available REST API Endpoints:")
    gr.Markdown("- **Health Check:** `GET /health`")
    gr.Markdown("- **Calculate Hazard:** `POST /calculate-hazard`")
    gr.Markdown("- **Interactive Swagger Docs:** `GET /docs`")

app = gr.mount_gradio_app(app, demo, path="/")

if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=7860)





