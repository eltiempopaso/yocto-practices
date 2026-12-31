SUMMARY = "Chess Station OS version"
LICENSE = "CLOSED"

OS_VERSION_FILE = "${TOPDIR}/../conf/os-version"

do_install() {
    install -d ${D}${sysconfdir}
    install -m 0644 ${OS_VERSION_FILE} \
        ${D}${sysconfdir}/os-version
}

FILES:${PN} = "${sysconfdir}/os-version"

do_install[vardeps] += "OS_VERSION_FILE"
