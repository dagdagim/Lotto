import { Body, Controller, HttpCode, HttpStatus, Post } from '@nestjs/common';
import { Public } from '@nestjs/authentication';
import { Throttle } from '@nestjs/throttler';
import { appError } from '../common/errors.js';
import { AuthService } from './auth.service.js';
import {
  loginSchema,
  otpRequestSchema,
  otpVerifySchema,
  registerSchema,
  resetConfirmSchema,
  resetRequestSchema,
  type Login,
  type OtpRequest,
  type OtpVerify,
  type Register,
  type ResetConfirm,
  type ResetRequest,
} from './auth.schemas.js';

const STRICT = { default: { limit: 5, ttl: 60_000 } };

@Public()
@Controller('auth')
export class AuthController {
  constructor(private readonly auth: AuthService) {}

  @Post('otp/request')
  @HttpCode(200)
  @Throttle(STRICT)
  requestOtp(@Body({ schema: otpRequestSchema }) body: OtpRequest) {
    return this.auth.requestOtp(body.phone);
  }

  @Post('otp/verify')
  @HttpCode(200)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  verifyOtp(@Body({ schema: otpVerifySchema }) body: OtpVerify) {
    return this.auth.verifyOtp(body.phone, body.code);
  }

  @Post('email/register')
  @Throttle(STRICT)
  register(@Body({ schema: registerSchema }) body: Register) {
    return this.auth.register(body);
  }

  @Post('email/login')
  @HttpCode(200)
  @Throttle({ default: { limit: 10, ttl: 60_000 } })
  login(@Body({ schema: loginSchema }) body: Login) {
    return this.auth.login(body);
  }

  @Post('password/reset')
  @HttpCode(200)
  @Throttle(STRICT)
  requestReset(@Body({ schema: resetRequestSchema }) body: ResetRequest) {
    return this.auth.requestPasswordReset(body.email);
  }

  @Post('password/reset/confirm')
  @HttpCode(200)
  @Throttle(STRICT)
  confirmReset(@Body({ schema: resetConfirmSchema }) body: ResetConfirm) {
    return this.auth.confirmPasswordReset(body.token, body.password);
  }

  @Post('google')
  @HttpCode(200)
  google() {
    throw appError(HttpStatus.NOT_IMPLEMENTED, 'GOOGLE_NOT_CONFIGURED', 'Google sign-in is not configured on this server.', {
      recoveryHint: 'Sign in with your phone number or email instead.',
    });
  }
}
