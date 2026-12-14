
SUMMARY = "Python client for the Lichess API"
HOMEPAGE = "https://github.com/lichess-org/berserk"
LICENSE = "GPL-3.0-or-later"
LIC_FILES_CHKSUM = "file://LICENSE;md5=d32239bcb673463ab874e80d47fae504"

PV = "0.14.0"

SRC_URI = "git://github.com/lichess-org/berserk.git;protocol=https;branch=master"
SRCREV = "70bf482a574f5cdae6d1eb54ffaa6cd676c59c04"

S = "${WORKDIR}/git"

inherit python_hatchling

RDEPENDS:${PN} += "\
    python3-requests \
    python3-ndjson \
    python3-dateutil \
    python3-deprecated \
    python3-typing-extensions \
"

