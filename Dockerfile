FROM python:3.12-slim

WORKDIR /app

# Playwright's default download is older than the Chrome security release.
# Install only its system dependencies, then verify both vendor archives by SHA-256.
COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt \
  && playwright install-deps chromium \
  && apt-get update \
  && apt-get install -y --no-install-recommends ca-certificates curl unzip \
  && apt-get clean && rm -rf /var/lib/apt/lists/*

RUN set -eu; \
    case "$(dpkg --print-architecture)" in \
      amd64) platform=linux64; sha=90a50ae501264dcba9ebacf3986475a8ca4fc42c455d06e431da85bea4cca423 ;; \
      arm64) platform=linux-arm64; sha=fe56e982b4c76a71884a0ebc624ad8c0e47a8b64675bca90e588036adfac3fe9 ;; \
      *) echo 'Unsupported Chrome for Testing architecture' >&2; exit 1 ;; \
    esac; \
    version=159.0.8154.59; \
    curl --proto '=https' --tlsv1.2 -fLSs --retry 3 \
      "https://storage.googleapis.com/chrome-for-testing-public/${version}/${platform}/chrome-${platform}.zip" \
      -o /tmp/rover-chrome.zip; \
    printf '%s  %s\n' "$sha" /tmp/rover-chrome.zip | sha256sum -c -; \
    unzip -q /tmp/rover-chrome.zip -d /opt; \
    mv "/opt/chrome-${platform}" /opt/rover-chrome; \
    rm /tmp/rover-chrome.zip; \
    /opt/rover-chrome/chrome --version | grep -F "$version"

ENV CHROME_EXECUTABLE_PATH=/opt/rover-chrome/chrome

COPY . .

ENV PYTHONUNBUFFERED=1

EXPOSE 8000

# Loopback-only unless the operator explicitly opts into container-network
# access with ROVER_BIND_HOST=0.0.0.0. docker-compose.yml does that internally
# while still publishing the host port on 127.0.0.1 only.
CMD ["sh", "-c", "exec python3 -m hypercorn main:app --bind \"${ROVER_BIND_HOST:-127.0.0.1}:8000\""]
