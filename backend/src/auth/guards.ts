import {
  applyDecorators,
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  SetMetadata,
  UseGuards,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import type { AdminRow } from '../db/schema.js';
import type { Principal } from './principal.js';

function principalOf(context: ExecutionContext): Principal | null {
  // The global authentication guard has already run and set request.user.
  return (context.switchToHttp().getRequest<{ user?: Principal | null }>().user ?? null);
}

/** Routes for signed-in app customers only. */
@Injectable()
export class CustomerGuard implements CanActivate {
  canActivate(context: ExecutionContext): boolean {
    if (principalOf(context)?.kind !== 'user') {
      throw new ForbiddenException({ statusCode: 403, code: 'CUSTOMER_ONLY', message: 'This endpoint is for app customers.' });
    }
    return true;
  }
}

const ADMIN_ROLES = 'nati:admin-roles';

/** Routes for admin-web operators, optionally limited to some roles. */
@Injectable()
export class AdminGuard implements CanActivate {
  constructor(private readonly reflector: Reflector) {}

  canActivate(context: ExecutionContext): boolean {
    const principal = principalOf(context);
    if (principal?.kind !== 'admin') {
      throw new ForbiddenException({ statusCode: 403, code: 'ADMIN_ONLY', message: 'Admin access required.' });
    }
    const roles = this.reflector.getAllAndOverride<AdminRow['role'][] | undefined>(ADMIN_ROLES, [
      context.getHandler(),
      context.getClass(),
    ]);
    if (roles?.length && !roles.includes(principal.admin.role)) {
      throw new ForbiddenException({ statusCode: 403, code: 'ROLE_FORBIDDEN', message: 'Your admin role cannot do this.' });
    }
    return true;
  }
}

export const CustomerOnly = () => UseGuards(CustomerGuard);

export const AdminOnly = (...roles: AdminRow['role'][]) =>
  applyDecorators(SetMetadata(ADMIN_ROLES, roles), UseGuards(AdminGuard));
