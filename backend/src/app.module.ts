import { Module } from '@nestjs/common';
import { ConfigModule, ConfigService } from '@nestjs/config';
import { TypeOrmModule } from '@nestjs/typeorm';
import { ScheduleModule } from '@nestjs/schedule';
import { EventEmitterModule } from '@nestjs/event-emitter';
import { AppController } from './app.controller';
import { AppService } from './app.service';
import { UsersModule } from './users/users.module';
import { AlertsModule } from './alerts/alerts.module';
import { SheltersModule } from './shelters/shelters.module';
import { FirebaseModule } from './firebase/firebase.module';
import { TsunamiModule } from './tsunami/tsunami.module';

@Module({
  imports: [
    ConfigModule.forRoot({
      isGlobal: true,
    }),
    EventEmitterModule.forRoot(),
    TypeOrmModule.forRootAsync({
      imports: [ConfigModule],
      inject: [ConfigService],
      useFactory: (configService: ConfigService) => {
        const databaseUrl = configService.get<string>('DATABASE_URL');
        const dbSsl = configService.get<string>('DB_SSL');
        const useSsl = dbSsl === 'true' || (databaseUrl && !databaseUrl.includes('localhost'));
        const shouldSynchronize =
          configService.get<string>('TYPEORM_SYNCHRONIZE') === 'true' ||
          configService.get<string>('NODE_ENV') !== 'production';

        if (databaseUrl) {
          return {
            type: 'postgres',
            url: databaseUrl,
            autoLoadEntities: true,
            synchronize: shouldSynchronize,
            ssl: useSsl ? { rejectUnauthorized: false } : false,
          };
        }

        return {
          type: 'postgres',
          host: configService.get<string>('DB_HOST', 'localhost'),
          port: configService.get<number>('DB_PORT', 5432),
          username: configService.get<string>('DB_USERNAME', 'suar_user'),
          password: configService.get<string>('DB_PASSWORD', 'suar_password'),
          database: configService.get<string>('DB_DATABASE', 'suar_db'),
          autoLoadEntities: true,
          synchronize: shouldSynchronize,
          ssl: useSsl ? { rejectUnauthorized: false } : false,
        };
      },
    }),
    ScheduleModule.forRoot(),
    UsersModule,
    AlertsModule,
    SheltersModule,
    FirebaseModule,
    TsunamiModule,
  ],
  controllers: [AppController],
  providers: [AppService],
})
export class AppModule {}
