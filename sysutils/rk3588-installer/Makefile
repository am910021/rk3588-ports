PORTNAME=	rk3588-installer
DISTVERSION=	0.6.20
PORTREVISION=	1
CATEGORIES=	sysutils

MAINTAINER=	am910021@gmail.com
COMMENT=	FreeBSD installer for RK3588 U-Boot systems

LICENSE=	BSD2CLAUSE

DISTFILES=
NO_ARCH=	yes
NO_BUILD=	yes

SUB_FILES=	rk3588-install rk3588-installer-start \
		rk3588_installer_start

PLIST_FILES=	sbin/rk3588-install \
		etc/rc.d/rk3588_installer_start \
		libexec/rk3588-installer-start \
		share/rk3588-installer/rc.conf.base \
		share/rk3588-installer/loader.conf.base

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

do-test:
	${SH} -n ${WRKDIR}/rk3588-install
	${SH} ${WRKDIR}/rk3588-install selftest
	${SH} -n ${WRKDIR}/rk3588-installer-start
	${SH} ${WRKDIR}/rk3588-installer-start selftest
	${SH} -n ${WRKDIR}/rk3588_installer_start

.include <bsd.port.mk>
