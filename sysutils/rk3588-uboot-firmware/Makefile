PORTNAME=	uboot-firmware
DISTVERSION=	2026.10
PORTREVISION=	4
CATEGORIES=	sysutils

MAINTAINER=	am910021@gmail.com
COMMENT=	Rockchip RK3588 U-Boot firmware images

FLAVORS=	nanopc_t6_lts g98 g98_v1 g98_v2
FLAVOR?=	${FLAVORS:[1]}
BOARD_NAME=	${FLAVOR:S/_/-/g}
PKGNAMEPREFIX=	rk3588-
PKGNAMESUFFIX=	-${BOARD_NAME}
DATADIR_REL=	share/${PORTNAME}-${BOARD_NAME}
DATADIR=	${PREFIX}/${DATADIR_REL}

DISTFILES=
NO_ARCH=	yes
NO_WRKSUBDIR=	yes
SUBPACKAGES=	mmc
SELF_DEPENDS=	mmc
COMMENT.mmc=	Rockchip RK3588 full MMC firmware images for installation
DESCR.mmc=	${DESCR}
UBOOT_BUILDER_ROOT?=	${.CURDIR:H:H:H:H}
FIRMWARE_LAYOUT?=	unified-v3

.if ${FLAVOR} == g98 || ${FLAVOR} == g98_v1 || ${FLAVOR} == g98_v2
FIRMWARE_PATCH_DIR=	${FILESDIR}/g98
.endif

.for capacity in 16 32
_BUNDLE_FILES=	idbloader.img u-boot.itb u-boot.bin u-boot.config \
		uboot-control.dtb freebsd-runtime.dtb logo.bmp logo.img \
		${BOARD_NAME}-uboot-${capacity}m-spi.bin \
		firmware-update-mmc.bin firmware-update-spi.bin \
		uboot-spi-update.request u-boot-rockchip-spi.bin \
		FIRMWARE-LAYOUT.txt BUILD-INFO.txt SHA256SUMS
PLIST_FILES:=	${PLIST_FILES}	${_BUNDLE_FILES:S|^|${DATADIR_REL}/${capacity}m/|}
PLIST_FILES.mmc:=	${PLIST_FILES.mmc} \
	${DATADIR_REL}/${capacity}m/${BOARD_NAME}-uboot-${capacity}m-mmc.bin
.endfor

do-build:
.for capacity in 16 32
	${SETENV} -u MAKEFLAGS -u MFLAGS BOARD=${BOARD_NAME} FIRMWARE_MIB=${capacity} \
	    BUILDER_ROOT="${UBOOT_BUILDER_ROOT}" UBOOT_VERSION=${DISTVERSION} \
	    FIRMWARE_LAYOUT="${FIRMWARE_LAYOUT}" \
	    WORK_ROOT="${WRKDIR}/firmware-work" FIRMWARE_PATCH_DIR="${FIRMWARE_PATCH_DIR}" \
	    ${SH} "${FILESDIR}/build-firmware.sh" "${WRKDIR}/firmware/${capacity}m"
.endfor

do-install:
.for capacity in 16 32
	${MKDIR} "${STAGEDIR}${DATADIR}/${capacity}m"
	cd "${WRKDIR}/firmware/${capacity}m" && \
	    ${COPYTREE_SHARE} . "${STAGEDIR}${DATADIR}/${capacity}m"
.endfor

.include <bsd.port.mk>
