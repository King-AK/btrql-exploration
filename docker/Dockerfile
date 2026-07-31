FROM debian:bookworm-slim

# Install dependencies for downloading and extracting
RUN apt-get update && apt-get install -y wget unzip ca-certificates && rm -rf /var/lib/apt/lists/*

# Use TARGETARCH to download the right version
ARG TARGETARCH

RUN echo "Building for architecture: ${TARGETARCH}" && \
    if [ "${TARGETARCH}" = "arm64" ]; then \
        wget -q https://btrql.com/downloads/btrql-postgresql-demo-linux-arm64.zip -O btrql.zip; \
    elif [ "${TARGETARCH}" = "amd64" ]; then \
        wget -q https://btrql.com/downloads/btrql-postgresql-demo-linux-x64.zip -O btrql.zip; \
    else \
        echo "Unsupported architecture: ${TARGETARCH}" && exit 1; \
    fi && \
    unzip btrql.zip -d /usr/local/btrql && \
    rm btrql.zip && \
    chmod +x /usr/local/btrql/bin/*

ENV PATH="/usr/local/btrql/bin:${PATH}"
ENV DOTNET_SYSTEM_GLOBALIZATION_INVARIANT=1

# Create a non-root user
RUN useradd -m -s /bin/bash btrqluser
USER btrqluser

# Set working directory
WORKDIR /workspace

# Keep container running
ENTRYPOINT ["sleep", "infinity"]
