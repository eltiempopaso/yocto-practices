SUMMARY = "Initialize persistent data directories"
LICENSE = "CLOSED"

SRC_URI = "file://persistent-data-init"

S = "${WORKDIR}"

do_install() {
    install -d ${D}${sysconfdir}/init.d

    install -m 0755 ${WORKDIR}/persistent-data-init \
        ${D}${sysconfdir}/init.d/persistent-data-init

    install -d ${D}${sysconfdir}/rcS.d

    ln -s ../init.d/persistent-data-init \
        ${D}${sysconfdir}/rcS.d/S99persistent-data-init
}

FILES:${PN} += " \
    ${sysconfdir}/init.d/persistent-data-init \
    ${sysconfdir}/rcS.d/S99persistent-data-init \
"