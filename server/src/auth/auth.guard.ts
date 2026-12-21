import {
  CanActivate,
  createParamDecorator,
  ExecutionContext,
  Injectable,
  SetMetadata,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import type { Request } from 'express';

import { AppError, ErrorCode } from '../common/errors';
import { AuthService, UserRow } from './auth.service';

export type Role = 'student' | 'lecturer';
const ROLES_KEY = 'roles';
const PUBLIC_KEY = 'public';

/** Chỉ người có một trong các vai trò này mới gọi được. */
export const Roles = (...roles: Role[]) => SetMetadata(ROLES_KEY, roles);
/** Không cần đăng nhập. */
export const Public = () => SetMetadata(PUBLIC_KEY, true);

export interface AuthedRequest extends Request {
  user: UserRow;
}

export const CurrentUser = createParamDecorator(
  (_: unknown, ctx: ExecutionContext): UserRow =>
    ctx.switchToHttp().getRequest<AuthedRequest>().user,
);

/** Mã thiết bị app gửi kèm mỗi request trong header X-Device-Id. */
export const DeviceId = createParamDecorator((_: unknown, ctx: ExecutionContext): string | null => {
  const v = ctx.switchToHttp().getRequest<Request>().header('x-device-id');
  return v && v.length <= 128 ? v : null;
});

@Injectable()
export class AuthGuard implements CanActivate {
  constructor(
    private readonly auth: AuthService,
    private readonly reflector: Reflector,
  ) {}

  async canActivate(ctx: ExecutionContext): Promise<boolean> {
    const targets = [ctx.getHandler(), ctx.getClass()];
    if (this.reflector.getAllAndOverride<boolean>(PUBLIC_KEY, targets)) return true;

    const req = ctx.switchToHttp().getRequest<AuthedRequest>();
    const header = req.header('authorization') ?? '';
    const token = header.startsWith('Bearer ') ? header.slice(7) : '';
    if (!token) throw new AppError(ErrorCode.AUTH_REQUIRED);
    req.user = await this.auth.userFromToken(token);

    const roles = this.reflector.getAllAndOverride<Role[] | undefined>(ROLES_KEY, targets);
    if (roles && !roles.includes(req.user.role)) throw new AppError(ErrorCode.AUTH_FORBIDDEN);
    return true;
  }
}
