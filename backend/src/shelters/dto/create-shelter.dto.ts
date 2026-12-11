import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { IsEnum, IsInt, IsNumber, IsOptional, IsString, Max, Min } from 'class-validator';
import { ShelterType } from '../entities/shelter.entity';

export { ShelterType };

export class CreateShelterDto {
  @ApiPropertyOptional({
    description: 'Name or title of the shelter/evacuation point',
    example: 'Posko Evakuasi Parangtritis',
  })
  @IsOptional()
  @IsString()
  name?: string;

  @ApiProperty({
    description: 'Latitude coordinate of the shelter',
    example: -7.968502,
  })
  @Type(() => Number)
  @IsNumber()
  @Min(-90)
  @Max(90)
  latitude: number;

  @ApiProperty({
    description: 'Longitude coordinate of the shelter',
    example: 110.255611,
  })
  @Type(() => Number)
  @IsNumber()
  @Min(-180)
  @Max(180)
  longitude: number;

  @ApiProperty({
    description:
      'Type of evacuation point: TPS (Tempat Pengungsian Sementara) or TPA (Tempat Pengungsian Akhir)',
    enum: ['TPS', 'TPA'],
    example: 'TPA',
  })
  @IsEnum(ShelterType)
  type: ShelterType;

  @ApiPropertyOptional({
    description: 'Maximum capacity of evacuees',
    example: 500,
  })
  @IsOptional()
  @Type(() => Number)
  @IsInt()
  @Min(0)
  capacity?: number;

  @ApiPropertyOptional({
    description: 'Operational status of shelter (active, full, inactive)',
    example: 'active',
  })
  @IsOptional()
  @IsString()
  status?: string;

  @ApiPropertyOptional({
    description: 'Additional notes or facilities description',
    example: 'Akses mudah dari jalan utama, dekat fasilitas kesehatan',
  })
  @IsOptional()
  @IsString()
  notes?: string;

  @ApiPropertyOptional({
    description: 'Source or origin of shelter data',
    example: 'digitized_bpbd_peta_2010',
  })
  @IsOptional()
  @IsString()
  source?: string;
}
