# WSO2 Integrator: MI 4.6.0 sobre JRE 21 (la distribucion oficial es un ZIP; el repositorio
# de Docker Hub wso2/wso2mi no mostraba la 4.6.0 al preparar este trabajo).
FROM eclipse-temurin:21-jre
ARG MI_VERSION=4.6.0
ENV MI_HOME=/opt/wso2mi
# Descarga por HTTPS solo los indices de main, donde estan estas dependencias.
RUN ubuntu_sources=/etc/apt/sources.list.d/ubuntu.sources \
 && cp "$ubuntu_sources" /tmp/ubuntu.sources \
 && sed -i -e '/^URIs:/s|http://|https://|g' -e 's/^Components:.*/Components: main/' "$ubuntu_sources" \
 && apt-get update \
 && apt-get install -y --no-install-recommends curl unzip ca-certificates \
 && mv /tmp/ubuntu.sources "$ubuntu_sources" \
 && rm -rf /var/lib/apt/lists/* \
 && curl -fsSL -o /tmp/mi.zip "https://github.com/wso2/product-integrator-mi/releases/download/v${MI_VERSION}/wso2mi-${MI_VERSION}.zip" \
 && unzip -q /tmp/mi.zip -d /opt \
 && mv /opt/wso2mi-${MI_VERSION} ${MI_HOME} \
 && rm /tmp/mi.zip
RUN printf '\n[synapse_properties]\n"synapse.timeout_handler_interval" = 500\n' >> "$MI_HOME/conf/deployment.toml"
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh
EXPOSE 8290 8253 9164
ENTRYPOINT ["/entrypoint.sh"]
