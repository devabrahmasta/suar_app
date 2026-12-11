import { ApiProperty } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { IsNotEmpty, IsNumber, IsString, Max, Min } from 'class-validator';

export class SimulateAlertDto {
  @ApiProperty({ example: 6.8, description: 'Earthquake magnitude (Mw)' })
  @Type(() => Number)
  @IsNumber()
  @Min(1.0)
  @Max(10.0)
  magnitude: number;

  @ApiProperty({ example: '15 km', description: 'Focal depth string or number' })
  @IsNotEmpty()
  depth: string | number;

  @ApiProperty({ example: -7.97, description: 'Epicenter latitude' })
  @Type(() => Number)
  @IsNumber()
  @Min(-90)
  @Max(90)
  latitude: number;

  @ApiProperty({ example: 110.36, description: 'Epicenter longitude' })
  @Type(() => Number)
  @IsNumber()
  @Min(-180)
  @Max(180)
  longitude: number;

  @ApiProperty({ example: 'Tidak berpotensi tsunami' })
  @IsString()
  @IsNotEmpty()
  potensi: string;

  @ApiProperty({ example: 'Yogyakarta (Simulasi Test)' })
  @IsString()
  @IsNotEmpty()
  wilayah: string;
}
