PORTNAME=	rge
PORTVERSION=	20260903
DISTVERSIONPREFIX=	v
CATEGORIES=	net
PKGNAMEPREFIX=	realtek-
FLAVORS=	generic g98
FLAVOR?=	${FLAVORS:[1]}
PKGNAMESUFFIX=	-kmod

.if ${FLAVOR} == g98
PORTREVISION=	1
PKGNAMESUFFIX=	-kmod-g98
CONFLICTS_INSTALL=	realtek-rge-kmod-[0-9]*
.if empty(EXTRA_PATCHES:M*/patch-g98-led-profile)
IGNORE=	requires the G98 LED patch from the builder
.endif
.else
CONFLICTS_INSTALL=	realtek-rge-kmod-g98-*
.endif

MAINTAINER=	am910021@gmail.com
COMMENT=	Kernel module for Realtek 8125/8126/8127 network cards
WWW=		https://github.com/am910021/if_rge_freebsd

LICENSE=	BSD2CLAUSE

USES=		kmod tar:tgz uidfix

USE_GITHUB=	yes
GH_ACCOUNT=	am910021
GH_PROJECT=	if_rge_freebsd
GH_TAGNAME=	174c64002edbd113e296976601ed11f0a3997c18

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

PLIST_FILES=	${KMODDIR}/if_rge.ko \
		share/man/man4/rge.4.gz

post-install:
	${INSTALL_MAN} ${FILESDIR}/rge.4 \
	    ${STAGEDIR}${PREFIX}/share/man/man4

.include <bsd.port.mk>
