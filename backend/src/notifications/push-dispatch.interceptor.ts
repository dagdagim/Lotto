import { Injectable, type CallHandler, type ExecutionContext, type NestInterceptor } from '@nestjs/common';
import { mergeMap, type Observable } from 'rxjs';
import { PushDispatcher } from './push-dispatcher.js';

/**
 * After a handler finishes (its transactions committed), pushes whatever
 * notifications it wrote, before the response goes out: serverless instances
 * may be frozen right after responding, so this can't be fire-and-forget.
 * A no-op unless this instance wrote notifications.
 */
@Injectable()
export class PushDispatchInterceptor implements NestInterceptor {
  constructor(private readonly push: PushDispatcher) {}

  intercept(_context: ExecutionContext, next: CallHandler): Observable<unknown> {
    return next.handle().pipe(
      mergeMap(async (data: unknown) => {
        await this.push.dispatchPending();
        return data;
      }),
    );
  }
}
