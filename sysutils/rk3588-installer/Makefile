PORTNAME=	rk3588-installer
DISTVERSION=	0.6.21
PORTREVISION=	3
CATEGORIES=	sysutils

MAINTAINER=	am910021@gmail.com
COMMENT=	FreeBSD installer for RK3588 U-Boot systems

LICENSE=	BSD2CLAUSE

DISTFILES=
FLAVORS=	generic nanopc_t6_lts g98 g98_v1 g98_v2
FLAVOR?=	${FLAVORS:[1]}
.if ${FLAVOR} != generic
BOARD_NAME=	${FLAVOR:S/_/-/g}
PKGNAMESUFFIX=	-${BOARD_NAME}
RUN_DEPENDS=	rk3588-uboot-firmware-${BOARD_NAME}-mmc>=2026.10_5:sysutils/rk3588-uboot-firmware@${FLAVOR}~mmc \
		rk3588-uboot-tools>=0.5.3_7:sysutils/rk3588-uboot-tools
.if ${FLAVOR} == nanopc_t6_lts
BOARD_PROFILE=	nanopc-t6-lts
RUN_DEPENDS+=	realtek-rge-kmod>=0:net/realtek-rge-kmod@generic \
		rtlbt-firmware>=0:comms/rtlbt-firmware
.else
BOARD_PROFILE=	g98
RUN_DEPENDS+=	realtek-rge-kmod-g98>=0:net/realtek-rge-kmod@g98 \
		motorcomm-yt921x-kmod-g98>=0:net/motorcomm-yt921x-kmod@g98
.endif
.endif

NO_ARCH=	yes
NO_BUILD=	yes

SUB_FILES=	rk3588-install rk3588-installer-start \
		rk3588_installer_start

PLIST_FILES=	sbin/rk3588-install \
		etc/rc.d/rk3588_installer_start \
		libexec/rk3588-installer-start \
		share/rk3588-installer/rc.conf.base \
		share/rk3588-installer/loader.conf.base
.if defined(BOARD_PROFILE)
PLIST_FILES+=	share/rk3588-installer/rc.conf.board \
		share/rk3588-installer/loader.conf.board \
		share/rk3588-installer/install.conf.board
.endif

do-install:
	${MKDIR} ${STAGEDIR}${PREFIX}/libexec
	${INSTALL_SCRIPT} ${WRKDIR}/rk3588-install \
	    ${STAGEDIR}${PREFIX}/sbin/rk3588-install
	${INSTALL_SCRIPT} ${WRKDIR}/rk3588-installer-start \
	    ${STAGEDIR}${PREFIX}/libexec/rk3588-installer-start
	${MKDIR} ${STAGEDIR}${PREFIX}/etc/rc.d
	${INSTALL_SCRIPT} ${WRKDIR}/rk3588_installer_start \
	    ${STAGEDIR}${PREFIX}/etc/rc.d/rk3588_installer_start
	${MKDIR} ${STAGEDIR}${PREFIX}/share/rk3588-installer
	${INSTALL_DATA} ${FILESDIR}/rc.conf.base ${FILESDIR}/loader.conf.base \
	    ${STAGEDIR}${PREFIX}/share/rk3588-installer
.if defined(BOARD_PROFILE)
	${INSTALL_DATA} ${FILESDIR}/rc.conf.${BOARD_PROFILE} \
	    ${STAGEDIR}${PREFIX}/share/rk3588-installer/rc.conf.board
	${INSTALL_DATA} ${FILESDIR}/loader.conf.${BOARD_PROFILE} \
	    ${STAGEDIR}${PREFIX}/share/rk3588-installer/loader.conf.board
	${INSTALL_DATA} ${FILESDIR}/install.conf.${BOARD_PROFILE} \
	    ${STAGEDIR}${PREFIX}/share/rk3588-installer/install.conf.board
.endif

do-test:
	${SH} -n ${WRKDIR}/rk3588-install
	${SH} ${WRKDIR}/rk3588-install selftest
	${SH} -n ${WRKDIR}/rk3588-installer-start
	${SH} ${WRKDIR}/rk3588-installer-start selftest
	${SH} -n ${WRKDIR}/rk3588_installer_start

.include <bsd.port.mk>
