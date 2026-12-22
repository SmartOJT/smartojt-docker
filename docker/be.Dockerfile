# ============================================================================
# Backend Fallback Multi-Stage Dockerfile (ASP.NET Core 10 Web API)
# Supports both single-project and multi-project .NET 10 solutions inside ./smartojt-be
# ============================================================================

FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src

COPY . .
RUN set -eux; \
    API_PROJ="$(find . -maxdepth 3 -name '*.API.csproj' | head -n 1)"; \
    if [ -z "$API_PROJ" ]; then \
        API_PROJ="$(find . -maxdepth 3 -name '*.csproj' | head -n 1)"; \
    fi; \
    if [ -z "$API_PROJ" ]; then \
        echo "ERROR: No .csproj found in smartojt-be! Check BE_BRANCH in .env."; \
        exit 1; \
    fi; \
    dotnet publish "$API_PROJ" -c Release -o /app/publish; \
    DLL_NAME="$(basename "$API_PROJ" .csproj).dll"; \
    printf '#!/bin/sh\nexec dotnet "/app/%s"\n' "$DLL_NAME" > /app/publish/entrypoint.sh; \
    chmod +x /app/publish/entrypoint.sh

FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS runtime
WORKDIR /app
ENV TZ=UTC
ENV ASPNETCORE_URLS=http://+:8080

COPY --from=build /app/publish .
EXPOSE 8080
ENTRYPOINT ["/app/entrypoint.sh"]
