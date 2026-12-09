PORTNAME=	rk3588-uboot-tools
DISTVERSION=	0.5.3
PORTREVISION=	4
CATEGORIES=	sysutils

MAINTAINER=	am910021@gmail.com
COMMENT=	Configure RK3588 U-Boot and stage verified firmware updates

LICENSE=	BSD2CLAUSE

DISTFILES=
NO_ARCH=	yes
NO_BUILD=	yes

CONFLICTS_INSTALL=	rk3588-uboot-config-* rk3588-uboot-flash-*

SUB_FILES=	rk3588-uboot-tools
SUB_LIST+=	DATADIR=${DATADIR}

PLIST_FILES=	sbin/rk3588-uboot-tools \
		share/${PORTNAME}/uboot-boot-entry.conf

do-install:
	${INSTALL_SCRIPT} ${WRKDIR}/rk3588-uboot-tools \
	    ${STAGEDIR}${PREFIX}/sbin/rk3588-uboot-tools
	${MKDIR} ${STAGEDIR}${DATADIR}
	${INSTALL_DATA} ${FILESDIR}/uboot-boot-entry.conf \
	    ${STAGEDIR}${DATADIR}/uboot-boot-entry.conf

do-test:
	${SH} -n ${WRKDIR}/rk3588-uboot-tools
	RK3588_ENTRY_TEMPLATE=${FILESDIR}/uboot-boot-entry.conf \
	    ${SH} ${WRKDIR}/rk3588-uboot-tools self-test

.include <bsd.port.mk>
