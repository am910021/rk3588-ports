PORTNAME=	yt921x
PORTVERSION=	20260905
CATEGORIES=	net
PKGNAMEPREFIX=	motorcomm-
FLAVORS=	generic g98
FLAVOR?=	${FLAVORS:[1]}
PKGNAMESUFFIX=	-kmod

.if ${FLAVOR} == g98
PKGNAMESUFFIX=	-kmod-g98
CONFLICTS_INSTALL=	motorcomm-yt921x-kmod-[0-9]*
.if empty(EXTRA_PATCHES:M*/patch-g98-led-profile)
IGNORE=	requires the G98 LED patch from the builder
.endif
.else
CONFLICTS_INSTALL=	motorcomm-yt921x-kmod-g98-*
.endif

MAINTAINER=	am910021@gmail.com
COMMENT=	Kernel module for Motorcomm YT921x Ethernet switches

LICENSE=	BSD2CLAUSE

USES=		kmod uidfix
USE_RC_SUBR=	yt921x_config

USE_GITHUB=	yes
GH_ACCOUNT=	am910021
GH_PROJECT=	if_yt921x_freebsd
GH_TAGNAME=	2c00588b138cdb7fb38e5a46e308ceb72e8addb5

WRKSRC_SUBDIR=	src

MAKE_ENV+=	MACHINE="${MACHINE}" MACHINE_ARCH="${MACHINE_ARCH}"
.if defined(TARGET)
MAKE_ENV+=	TARGET="${TARGET}"
.endif
.if defined(TARGET_ARCH)
MAKE_ENV+=	TARGET_ARCH="${TARGET_ARCH}"
.endif
.if defined(KERNBUILDDIR)
MAKE_ENV+=	KERNBUILDDIR="${KERNBUILDDIR}"
.endif

PLIST_FILES=	${KMODDIR}/yt921x.ko

.include <bsd.port.mk>
