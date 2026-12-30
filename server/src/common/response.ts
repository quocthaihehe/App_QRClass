import { CallHandler, ExecutionContext, Injectable, NestInterceptor, StreamableFile } from '@nestjs/common';
import { map, Observable } from 'rxjs';

export interface ApiResponse {
  status: boolean;
  message: string;
  code: string;
  data: unknown;
}

/** Bọc mọi kết quả thành { status, message, code, data }. Ảnh và trang chiếu thì trả nguyên bản */
@Injectable()
export class ResponseInterceptor implements NestInterceptor {
  intercept(context: ExecutionContext, next: CallHandler): Observable<unknown> {
    const isPage = context.getHandler().name === 'page';
    return next.handle().pipe(
      map((data) => {
        if (isPage || data instanceof StreamableFile) {
          return data;
        }
        const response: ApiResponse = { status: true, message: '', code: '', data: data ?? null };
        return response;
      }),
    );
  }
}
