FROM alpine:3.20

# postgresql16-client: pg_dump, psql, pg_isready (сервер нұсқасымен сәйкес - 16)
RUN apk add --no-cache bash postgresql16-client tzdata

COPY scripts/ /scripts/
RUN chmod +x /scripts/*.sh && mkdir -p /backups

ENV BACKUP_DIR=/backups

HEALTHCHECK --interval=60s --timeout=10s --start-period=30s --retries=3 \
  CMD /scripts/healthcheck.sh

ENTRYPOINT ["/scripts/entrypoint.sh"]
