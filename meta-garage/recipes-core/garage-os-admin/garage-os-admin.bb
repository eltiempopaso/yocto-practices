SUMMARY = "Garage OS Administration Web Server"
DESCRIPTION = "Local web administration interface for Garage OS firmware updates"
LICENSE = "CLOSED"

SRC_URI = " \
    file://server.py \
    file://api/firmware.py \
    file://services/firmware_manager.py \
    file://static/index.html \
    file://static/app.js \
    file://static/style.css \
    file://garage-os-admin.init \
"

S = "${WORKDIR}"

inherit update-rc.d

INITSCRIPT_NAME = "garage-os-admin"
INITSCRIPT_PARAMS = "defaults 90 10"

RDEPENDS:${PN} += " \
    python3-core \
    python3-netserver \
    python3-json \
    python3-logging \
    python3-misc \
"

do_install() {
    install -d ${D}${libdir}/garage-os-admin
    install -d ${D}${libdir}/garage-os-admin/api
    install -d ${D}${libdir}/garage-os-admin/services
    install -d ${D}${libdir}/garage-os-admin/static

    install -m 0644 ${WORKDIR}/server.py \
        ${D}${libdir}/garage-os-admin/

    install -m 0644 ${WORKDIR}/api/firmware.py \
        ${D}${libdir}/garage-os-admin/api/

    install -m 0644 ${WORKDIR}/services/firmware_manager.py \
        ${D}${libdir}/garage-os-admin/services/

    install -m 0644 ${WORKDIR}/static/* \
        ${D}${libdir}/garage-os-admin/static/

    touch ${D}${libdir}/garage-os-admin/api/__init__.py
    touch ${D}${libdir}/garage-os-admin/services/__init__.py

    install -d ${D}${sysconfdir}/init.d

    install -m 0755 ${WORKDIR}/garage-os-admin.init \
        ${D}${sysconfdir}/init.d/garage-os-admin
}

FILES:${PN} += " \
    ${libdir}/garage-os-admin \
    ${sysconfdir}/init.d/garage-os-admin \
"