import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { IsNotEmpty, IsNumber, IsOptional, IsString, Max, Min } from 'class-validator';

export class RegisterDeviceDto {
  @ApiProperty({
    description: 'Unique identifier of the physical mobile device',
    example: 'device-uuid-1234-xyz',
  })
  @IsString()
  @IsNotEmpty()
  deviceId: string;

  @ApiProperty({
    description: 'Firebase Cloud Messaging (FCM) token for targeted emergency alerts',
    example: 'fcm-token-sample-abc-123',
  })
  @IsString()
  @IsNotEmpty()
  fcmToken: string;

  @ApiPropertyOptional({
    description: 'Dwelling/home building type (e.g., Rumah, Apartemen, Ruko)',
    example: 'Rumah',
  })
  @IsOptional()
  @IsString()
  homeType?: string;

  @ApiPropertyOptional({
    description: 'Latitude coordinate of home/primary location',
    example: -7.7956,
  })
  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(-90)
  @Max(90)
  homeLatitude?: number;

  @ApiPropertyOptional({
    description: 'Longitude coordinate of home/primary location',
    example: 110.3695,
  })
  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(-180)
  @Max(180)
  homeLongitude?: number;
}
