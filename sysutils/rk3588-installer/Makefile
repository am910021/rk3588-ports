PORTNAME=	rk3588-installer
DISTVERSION=	0.6.14
CATEGORIES=	sysutils

MAINTAINER=	am910021@gmail.com
COMMENT=	FreeBSD installer for RK3588 U-Boot systems

LICENSE=	BSD2CLAUSE

DISTFILES=
NO_ARCH=	yes
NO_BUILD=	yes

SUB_FILES=	rk3588-install

PLIST_FILES=	sbin/rk3588-install \
		share/rk3588-installer/rc.conf.base \
		share/rk3588-installer/loader.conf.base

do-install:
	${INSTALL_SCRIPT} ${WRKDIR}/rk3588-install \
	    ${STAGEDIR}${PREFIX}/sbin/rk3588-install
	${MKDIR} ${STAGEDIR}${PREFIX}/share/rk3588-installer
	${INSTALL_DATA} ${FILESDIR}/rc.conf.base ${FILESDIR}/loader.conf.base \
	    ${STAGEDIR}${PREFIX}/share/rk3588-installer

do-test:
	${SH} -n ${WRKDIR}/rk3588-install
	${SH} ${WRKDIR}/rk3588-install selftest

.include <bsd.port.mk>
