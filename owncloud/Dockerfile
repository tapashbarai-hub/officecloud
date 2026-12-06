ARG OWNCLOUD_VERSION=10.16
FROM owncloud/server:${OWNCLOUD_VERSION}

ARG ONLYOFFICE_APP_VERSION=v10.0.0

LABEL org.opencontainers.image.title="ownCloud with preinstalled ONLYOFFICE connector" \
      org.opencontainers.image.description="ownCloud Server with ONLYOFFICE connector baked in and auto-configured as the default document editor" \
      org.opencontainers.image.licenses="GPL-3.0-or-later"

# Bake the ONLYOFFICE integration app directly into the image so it is
# available immediately without depending on external marketplace access at runtime.
RUN mkdir -p /opt/onlyoffice \
    && curl -sSfL "https://github.com/ONLYOFFICE/onlyoffice-owncloud/releases/download/${ONLYOFFICE_APP_VERSION}/onlyoffice.tar.gz" -o /tmp/onlyoffice.tar.gz \
    && tar -xzf /tmp/onlyoffice.tar.gz -C /opt/onlyoffice \
    && rm -f /tmp/onlyoffice.tar.gz

COPY 90-onlyoffice.sh /etc/pre_server.d/90-onlyoffice.sh
RUN sed -i 's/\r$//' /etc/pre_server.d/90-onlyoffice.sh \
    && chmod +x /etc/pre_server.d/90-onlyoffice.sh
