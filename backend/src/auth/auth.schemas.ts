import { z } from 'zod';

export const otpRequestSchema = z.object({ phone: z.string().trim().min(9).max(20) });
export const otpVerifySchema = z.object({
  phone: z.string().trim().min(9).max(20),
  code: z.string().trim().regex(/^\d{6}$/, 'Enter the 6-digit code'),
});
export const registerSchema = z.object({
  fullName: z.string().trim().min(2).max(80),
  phone: z.string().trim().min(9).max(20),
  email: z.email().trim().toLowerCase(),
  password: z.string().min(8).max(200),
});
export const loginSchema = z.object({
  email: z.email().trim().toLowerCase(),
  password: z.string().min(1).max(200),
});
export const resetRequestSchema = z.object({ email: z.email().trim().toLowerCase() });
export const resetConfirmSchema = z.object({
  token: z.string().min(20).max(200),
  password: z.string().min(8).max(200),
});

export type OtpRequest = z.infer<typeof otpRequestSchema>;
export type OtpVerify = z.infer<typeof otpVerifySchema>;
export type Register = z.infer<typeof registerSchema>;
export type Login = z.infer<typeof loginSchema>;
export type ResetRequest = z.infer<typeof resetRequestSchema>;
export type ResetConfirm = z.infer<typeof resetConfirmSchema>;

/** Telegram.WebApp.initData, exactly as the Mini App received it. */
export const telegramInitDataSchema = z.object({ initData: z.string().min(1).max(4096) });
export type TelegramInitData = z.infer<typeof telegramInitDataSchema>;
