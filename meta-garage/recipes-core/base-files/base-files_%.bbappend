FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

SRC_URI += " \
    file://fstab \
    file://fw_env.config \
"

do_install:append() {
    install -d ${D}${sysconfdir}
    install -m 0644 ${WORKDIR}/fstab ${D}${sysconfdir}/fstab
    install -m 0644 ${WORKDIR}/fw_env.config ${D}${sysconfdir}/fw_env.config

    install -d ${D}/data
}

FILES:${PN} += " \
    ${sysconfdir}/fstab \
    ${sysconfdir}/fw_env.config \
    /data \
"