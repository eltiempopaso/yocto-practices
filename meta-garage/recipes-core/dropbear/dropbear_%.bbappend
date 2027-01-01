FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

SRC_URI += "file://dropbear"

do_install:append() {
    install -d ${D}${sysconfdir}/default

    install -m 0644 ${WORKDIR}/dropbear \
        ${D}${sysconfdir}/default/dropbear
}