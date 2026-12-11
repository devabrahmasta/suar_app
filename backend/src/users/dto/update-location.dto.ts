import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { IsBoolean, IsNotEmpty, IsNumber, IsOptional, IsString, Max, Min } from 'class-validator';

export class UpdateLocationDto {
  @ApiProperty({
    description: 'Unique identifier of the registered device',
    example: 'device-uuid-1234-xyz',
  })
  @IsString()
  @IsNotEmpty()
  deviceId: string;

  @ApiProperty({
    description: 'Current latitude coordinate of the device',
    example: -7.7956,
  })
  @Type(() => Number)
  @IsNumber()
  @Min(-90)
  @Max(90)
  latitude: number;

  @ApiProperty({
    description: 'Current longitude coordinate of the device',
    example: 110.3695,
  })
  @Type(() => Number)
  @IsNumber()
  @Min(-180)
  @Max(180)
  longitude: number;

  @ApiPropertyOptional({
    description: 'Optional boolean status evaluated locally by Flutter client indicating if user is in Tsunami Red Zone',
    example: true,
  })
  @IsOptional()
  @IsBoolean()
  isRedZone?: boolean;
}
