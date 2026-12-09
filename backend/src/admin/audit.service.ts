import { Injectable } from '@nestjs/common';
import { InjectDrizzle } from '@nestjs/drizzle';
import { count, desc, eq } from 'drizzle-orm';
import type { Database } from '../db/database.js';
import { admins, auditLogs } from '../db/schema.js';
import { pageOffset, type Page } from '../common/pagination.js';

@Injectable()
export class AuditService {
  constructor(@InjectDrizzle() private readonly db: Database) {}

  async log(
    adminId: string,
    action: string,
    entityType: string,
    entityId: string | null,
    details: Record<string, unknown> = {},
  ) {
    await this.db.insert(auditLogs).values({ adminId, action, entityType, entityId, details });
  }

  async list(q: { page: number; pageSize: number }): Promise<Page<unknown>> {
    const [items, [{ total }]] = await Promise.all([
      this.db
        .select({
          id: auditLogs.id,
          action: auditLogs.action,
          entityType: auditLogs.entityType,
          entityId: auditLogs.entityId,
          details: auditLogs.details,
          createdAt: auditLogs.createdAt,
          adminEmail: admins.email,
          adminName: admins.fullName,
        })
        .from(auditLogs)
        .leftJoin(admins, eq(admins.id, auditLogs.adminId))
        .orderBy(desc(auditLogs.createdAt))
        .limit(q.pageSize)
        .offset(pageOffset(q)),
      this.db.select({ total: count() }).from(auditLogs),
    ]);
    return { items, total, page: q.page, pageSize: q.pageSize };
  }
}
