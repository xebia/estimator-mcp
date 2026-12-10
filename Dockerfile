FROM mcr.microsoft.com/dotnet/sdk:10.0 AS build
WORKDIR /src

# Restore (layer cache)
# Central package management: without these, restore has no PackageVersion
# items and fails with NU1015. Copied first so the layer cache still invalidates
# only on package version changes, not on every source edit.
COPY Directory.Build.props Directory.Packages.props ./
COPY src/EstimatorMcp.Models/EstimatorMcp.Models.csproj src/EstimatorMcp.Models/
COPY src/EstimatorMcp.Web/EstimatorMcp.Web.csproj src/EstimatorMcp.Web/
RUN dotnet restore src/EstimatorMcp.Web/EstimatorMcp.Web.csproj

# Build & publish
COPY src/EstimatorMcp.Models/ src/EstimatorMcp.Models/
COPY src/EstimatorMcp.Web/ src/EstimatorMcp.Web/
RUN dotnet publish src/EstimatorMcp.Web/EstimatorMcp.Web.csproj \
    -c Release -o /app/publish --no-restore

FROM mcr.microsoft.com/dotnet/aspnet:10.0 AS final
WORKDIR /app

# Copy published app
COPY --from=build /app/publish .

# The app writes ./logs (ESTIMATOR_LOGS_PATH default) and ./estimator.db
# (DatabasePath default) relative to WORKDIR, both under /app. COPY --from
# lands root-owned, so as USER app the process cannot create either and
# crashes on startup. Hand /app to the unprivileged user and pre-create logs.
RUN mkdir -p /app/logs && chown -R app:app /app

# Include catalog seed data for first-startup seeding
# DbSeeder looks in data/catalogs/ relative to AppContext.BaseDirectory by default
COPY --chown=app:app \
    src/CatalogEditor/CatalogEditor/CatalogEditor/data/catalogs/ \
    ./data/catalogs/

USER app
EXPOSE 8080

ENV ASPNETCORE_URLS=http://+:8080

ENTRYPOINT ["dotnet", "EstimatorMcp.Web.dll"]
