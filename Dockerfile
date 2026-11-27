# ══════════════════════════════════════════════════════════════════════════════
# Playwright E2E test runner
#
# Official Playwright image: ships Node, Chromium/Firefox/WebKit and every OS
# library they need. The tag MUST match the @playwright/test version in
# package-lock.json (currently 1.58.2) or the browsers won't be found.
# ══════════════════════════════════════════════════════════════════════════════
FROM mcr.microsoft.com/playwright:v1.58.2-noble

WORKDIR /app

# Install dependencies first so this layer is cached until the lockfile changes.
COPY package.json package-lock.json ./
RUN npm ci --no-audit --no-fund

# Test sources. docker-compose.yml also bind-mounts these, so local edits are
# picked up without rebuilding the image.
COPY playwright.config.ts ./
COPY tests ./tests

# CI=true keeps Playwright in CI mode; HTML_OPEN=never stops the HTML reporter
# from starting a report server on failure (which would hang the container).
ENV CI=true \
    PLAYWRIGHT_HTML_OPEN=never

ENTRYPOINT ["npx", "playwright", "test"]
CMD ["--reporter=html,line"]
