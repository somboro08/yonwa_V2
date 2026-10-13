globalThis.__nitro_main__ = import.meta.url;
import { a as defineHandler, d as NodeResponse, f as serve, n as HTTPError, o as defineLazyEventHandler, t as H3Core, u as toEventHandler } from "./_libs/h3+rou3+srvx.mjs";
import { i as withoutTrailingSlash, n as joinURL, r as withLeadingSlash, t as decodePath } from "./_libs/ufo.mjs";
import { promises } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, resolve } from "node:path";
//#region node_modules/nitro/dist/runtime/internal/route-rules.mjs
var headers = ((m) => function headersRouteRule(event) {
	for (const [key, value] of Object.entries(m.options || {})) event.res.headers.set(key, value);
});
//#endregion
//#region #nitro/virtual/public-assets-data
var public_assets_data_default = {
	"/favicon.svg": {
		"type": "image/svg+xml",
		"etag": "\"146-BaRRMEiVhsuJQm3207+caP8C6r0\"",
		"mtime": "2026-09-19T17:56:00.000Z",
		"size": 326,
		"path": "../public/favicon.svg"
	},
	"/manifest.webmanifest": {
		"type": "application/manifest+json",
		"etag": "\"641-BXpFKZvQuZ6kQUgNAlku+fmFeLs\"",
		"mtime": "2026-10-13T11:44:11.323Z",
		"size": 1601,
		"path": "../public/manifest.webmanifest"
	},
	"/og.jpg": {
		"type": "image/jpeg",
		"etag": "\"ad8a-8qIUtb80AI5yaOX5P00AvPEuLrw\"",
		"mtime": "2026-09-19T17:56:00.000Z",
		"size": 44426,
		"path": "../public/og.jpg"
	},
	"/robots.txt": {
		"type": "text/plain; charset=utf-8",
		"etag": "\"a2-g+4UpX4lTeW97ynTKyJAqnXqyr0\"",
		"mtime": "2026-10-13T11:49:27.169Z",
		"size": 162,
		"path": "../public/robots.txt"
	},
	"/sw.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"aab-tZ/DBEE0T59LBo2HPkYHnPGJ95I\"",
		"mtime": "2026-10-13T11:44:51.288Z",
		"size": 2731,
		"path": "../public/sw.js"
	},
	"/yonwa-background-abstract-forms-thumb.webp": {
		"type": "image/webp",
		"etag": "\"1ace-B3BWY/TA6doARElMKmVvgaz9VWU\"",
		"mtime": "2026-10-13T10:06:00.672Z",
		"size": 6862,
		"path": "../public/yonwa-background-abstract-forms-thumb.webp"
	},
	"/yonwa-background-abstract-forms.webp": {
		"type": "image/webp",
		"etag": "\"42f72-skCFuJp9Brm7w9uNTH1agC6HBQA\"",
		"mtime": "2026-10-13T10:05:40.194Z",
		"size": 274290,
		"path": "../public/yonwa-background-abstract-forms.webp"
	},
	"/yonwa-background-golden-coast-thumb.webp": {
		"type": "image/webp",
		"etag": "\"2402-IzNEgr9Iu0VVW5i1/lHK/Isq1Us\"",
		"mtime": "2026-10-13T10:06:00.773Z",
		"size": 9218,
		"path": "../public/yonwa-background-golden-coast-thumb.webp"
	},
	"/yonwa-background-sculptural-thumb.webp": {
		"type": "image/webp",
		"etag": "\"169e-DJ/5KBlmyZWYb5Wclz0a+2BcZjM\"",
		"mtime": "2026-10-13T10:06:00.602Z",
		"size": 5790,
		"path": "../public/yonwa-background-sculptural-thumb.webp"
	},
	"/yonwa-background-sculptural.webp": {
		"type": "image/webp",
		"etag": "\"580a2-qVleqzIOcv+IUwfa15JcjhP2HQw\"",
		"mtime": "2026-10-13T10:05:40.194Z",
		"size": 360610,
		"path": "../public/yonwa-background-sculptural.webp"
	},
	"/assets/admin.events-DNjUw8NO.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"ddc-4WJj0mTqzfVDZJZMH0BOMxJZbIA\"",
		"mtime": "2026-10-13T11:51:13.535Z",
		"size": 3548,
		"path": "../public/assets/admin.events-DNjUw8NO.js"
	},
	"/assets/artisan-application-C2zWbGSn.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"2b7e-6eAQKg9pyc9ObukTM002kCfW6xs\"",
		"mtime": "2026-10-13T11:51:13.535Z",
		"size": 11134,
		"path": "../public/assets/artisan-application-C2zWbGSn.js"
	},
	"/assets/artisan-media-manager-BAfVK6sm.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"476a-AkSThiOfsZya6NcjCIzy44Jx3So\"",
		"mtime": "2026-10-13T11:51:13.535Z",
		"size": 18282,
		"path": "../public/assets/artisan-media-manager-BAfVK6sm.js"
	},
	"/assets/artisan-media-section-CZyAbRaR.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"ede-0Q0VPAwFLKiPehzKvuCe4cfGjgM\"",
		"mtime": "2026-10-13T11:51:13.535Z",
		"size": 3806,
		"path": "../public/assets/artisan-media-section-CZyAbRaR.js"
	},
	"/assets/artisan._id-D4vmLeh4.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"92e-Myfj6a3/R7aw0FuKG03HgiKZt/c\"",
		"mtime": "2026-10-13T11:51:13.535Z",
		"size": 2350,
		"path": "../public/assets/artisan._id-D4vmLeh4.js"
	},
	"/assets/artisan._id.calendar-DFjo833j.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"2841-zUwaj7VhZRX3NqjKh/+G4JZp7UE\"",
		"mtime": "2026-10-13T11:51:13.535Z",
		"size": 10305,
		"path": "../public/assets/artisan._id.calendar-DFjo833j.js"
	},
	"/assets/artisan._id.experiences-lHT5RUSZ.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"576-L6Dvq/vX44bj746+Q5X0D6Qv2Jc\"",
		"mtime": "2026-10-13T11:51:13.535Z",
		"size": 1398,
		"path": "../public/assets/artisan._id.experiences-lHT5RUSZ.js"
	},
	"/assets/auth.callback-jNe6xtvU.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"9cd-/1+MObKZbEcdb5D/nT+CwtHeUNI\"",
		"mtime": "2026-10-13T11:51:13.535Z",
		"size": 2509,
		"path": "../public/assets/auth.callback-jNe6xtvU.js"
	},
	"/assets/booking._id-BTzOv-70.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"edc-kZdo7gw413vcuE1fZKrOdui2uKs\"",
		"mtime": "2026-10-13T11:51:13.535Z",
		"size": 3804,
		"path": "../public/assets/booking._id-BTzOv-70.js"
	},
	"/assets/bookings-COtLI30P.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"1214-YK5IT6xm3iPW7CKr5f+hRUOqdYA\"",
		"mtime": "2026-10-13T11:51:13.535Z",
		"size": 4628,
		"path": "../public/assets/bookings-COtLI30P.js"
	},
	"/assets/buy._id-CEtDxWyB.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"17da-C6Ow+ddKQKlGiNsVsyan6Y28HTc\"",
		"mtime": "2026-10-13T11:51:13.535Z",
		"size": 6106,
		"path": "../public/assets/buy._id-CEtDxWyB.js"
	},
	"/assets/conversation._id-DyO-tF1U.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"a69-Mvk04oCC3SlGQrs8VLuBRSJZzAI\"",
		"mtime": "2026-10-13T11:51:13.535Z",
		"size": 2665,
		"path": "../public/assets/conversation._id-DyO-tF1U.js"
	},
	"/assets/conversations-Dt-GDhWF.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"8b8-l4Uge5DPsOokbPb2GUP1Iyp3Gwk\"",
		"mtime": "2026-10-13T11:51:13.535Z",
		"size": 2232,
		"path": "../public/assets/conversations-Dt-GDhWF.js"
	},
	"/yonwa-background-golden-coast.webp": {
		"type": "image/webp",
		"etag": "\"95cba-5oCxwsHFRvlvJBMh+Y7xHC2utFg\"",
		"mtime": "2026-10-13T10:05:40.684Z",
		"size": 613562,
		"path": "../public/yonwa-background-golden-coast.webp"
	},
	"/yonwa.png": {
		"type": "image/png",
		"etag": "\"17e0b6-hc5r1q88HoaUy96TsFRq5DpLBYQ\"",
		"mtime": "2026-09-19T17:56:00.000Z",
		"size": 1564854,
		"path": "../public/yonwa.png"
	},
	"/assets/edit-profile-Dp1bq3ZR.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"1050-WdgcKm85/AMUB3nigg71Cy87Hok\"",
		"mtime": "2026-10-13T11:51:13.551Z",
		"size": 4176,
		"path": "../public/assets/edit-profile-Dp1bq3ZR.js"
	},
	"/assets/event._id-FgjOJY3x.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"164b-8cLMF5AYCiHiPeGfi4KfHqDQRQc\"",
		"mtime": "2026-10-13T11:51:13.551Z",
		"size": 5707,
		"path": "../public/assets/event._id-FgjOJY3x.js"
	},
	"/assets/experience._id-2Z0thhm9.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"476b-8XuSrArZyu5sHK7/q1HwR+ooWHA\"",
		"mtime": "2026-10-13T11:51:13.551Z",
		"size": 18283,
		"path": "../public/assets/experience._id-2Z0thhm9.js"
	},
	"/assets/explore-CJKZFbGv.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"14bf-b4LvU3Osl1PT60SAlCJKt0T2KIM\"",
		"mtime": "2026-10-13T11:51:13.551Z",
		"size": 5311,
		"path": "../public/assets/explore-CJKZFbGv.js"
	},
	"/assets/eye-Z8e1st3e.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"f1-+aZvLOX+RM45lvSQeC1jDVaasjQ\"",
		"mtime": "2026-10-13T11:51:13.551Z",
		"size": 241,
		"path": "../public/assets/eye-Z8e1st3e.js"
	},
	"/assets/favorites-UWR5vb3t.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"422-9C+00sezqHtJkDMDg2KiBaBblyE\"",
		"mtime": "2026-10-13T11:51:13.551Z",
		"size": 1058,
		"path": "../public/assets/favorites-UWR5vb3t.js"
	},
	"/assets/film-CJsAnh9k.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"188-S4jPM+GRbf5X0AJcsk+toN47EZ8\"",
		"mtime": "2026-10-13T11:51:13.551Z",
		"size": 392,
		"path": "../public/assets/film-CJsAnh9k.js"
	},
	"/assets/icons-CXxOqlmL.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"f73-0aEP2dcOdSgZkC2nEaV1I0nsrVM\"",
		"mtime": "2026-10-13T11:51:13.551Z",
		"size": 3955,
		"path": "../public/assets/icons-CXxOqlmL.js"
	},
	"/assets/image-DLDQOcEP.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"fe-a4AcPpTYl+QDUhpY39yJ9Dig//Y\"",
		"mtime": "2026-10-13T11:51:13.557Z",
		"size": 254,
		"path": "../public/assets/image-DLDQOcEP.js"
	},
	"/assets/immersive-gallery-j030ZiTA.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"3d4e-Is96/D1NApSSu3i2GJR8pQELERc\"",
		"mtime": "2026-10-13T11:51:13.557Z",
		"size": 15694,
		"path": "../public/assets/immersive-gallery-j030ZiTA.js"
	},
	"/assets/installer-B-yFh9oz.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"11e5-pLXLFQh99cRkJzt9+wgjMiy9qZA\"",
		"mtime": "2026-10-13T11:51:13.557Z",
		"size": 4581,
		"path": "../public/assets/installer-B-yFh9oz.js"
	},
	"/assets/journal-Cq6t3a15.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"1451-gfPAnNaPaY3/t8TtGLJZ8EeMuyc\"",
		"mtime": "2026-10-13T11:51:13.557Z",
		"size": 5201,
		"path": "../public/assets/journal-Cq6t3a15.js"
	},
	"/assets/index-xwZKjeDA.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"6d898-hQVww2EAgLSesXUX4FtZdR6d8vk\"",
		"mtime": "2026-10-13T11:51:13.535Z",
		"size": 448664,
		"path": "../public/assets/index-xwZKjeDA.js"
	},
	"/assets/link-Ca5Rmxmv.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"5390-UETPrpejrq+0icpIq9t9dfSSk8s\"",
		"mtime": "2026-10-13T11:51:13.557Z",
		"size": 21392,
		"path": "../public/assets/link-Ca5Rmxmv.js"
	},
	"/assets/notifications-Cta5mvCi.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"a3d-iPH3y2MR0GRZZbFQYtMmF6yxOs4\"",
		"mtime": "2026-10-13T11:51:13.557Z",
		"size": 2621,
		"path": "../public/assets/notifications-Cta5mvCi.js"
	},
	"/assets/pay._token-BZyuUh9V.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"974-jIosdoI9/f6uzNZHz3a+/RXzvWg\"",
		"mtime": "2026-10-13T11:51:13.557Z",
		"size": 2420,
		"path": "../public/assets/pay._token-BZyuUh9V.js"
	},
	"/assets/preload-helper-DOZJdlti.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"15e7-d19gYK/qsqxeEv7QMoS89m7SzF0\"",
		"mtime": "2026-10-13T11:51:13.557Z",
		"size": 5607,
		"path": "../public/assets/preload-helper-DOZJdlti.js"
	},
	"/assets/profile-Dw9Psmrf.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"5652-7RvshUejC08SFLMV4FoL6s2sQz8\"",
		"mtime": "2026-10-13T11:51:13.557Z",
		"size": 22098,
		"path": "../public/assets/profile-Dw9Psmrf.js"
	},
	"/assets/publish-vh-t_kPv.css": {
		"type": "text/css; charset=utf-8",
		"etag": "\"3af7-hJRdDJQQrsTdSxJ69xb7a611WZ4\"",
		"mtime": "2026-10-13T11:51:13.567Z",
		"size": 15095,
		"path": "../public/assets/publish-vh-t_kPv.css"
	},
	"/assets/routes-C9wzPf8C.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"39d1-1x4Seo13LB4TtfMvjU13SxT6xv4\"",
		"mtime": "2026-10-13T11:51:13.557Z",
		"size": 14801,
		"path": "../public/assets/routes-C9wzPf8C.js"
	},
	"/assets/scratch-card-86dy-uKB.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"157b-kxMnrJz/cObdoGxTDXGzsbPEP3Y\"",
		"mtime": "2026-10-13T11:51:13.557Z",
		"size": 5499,
		"path": "../public/assets/scratch-card-86dy-uKB.js"
	},
	"/assets/send-C8ALwduC.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"29a-r9ra+bJYS5MhMUjLtr2qz/r+qqs\"",
		"mtime": "2026-10-13T11:51:13.557Z",
		"size": 666,
		"path": "../public/assets/send-C8ALwduC.js"
	},
	"/assets/publish-CUSUbJ44.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"276ce-nQCz4L5PWXTGR9eml6/xyKmkPfg\"",
		"mtime": "2026-10-13T11:51:13.557Z",
		"size": 161486,
		"path": "../public/assets/publish-CUSUbJ44.js"
	},
	"/assets/series-duEPUMwk.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"7a8-xcDByuvsZT2ZPQF3ncPYdyYpesc\"",
		"mtime": "2026-10-13T11:51:13.567Z",
		"size": 1960,
		"path": "../public/assets/series-duEPUMwk.js"
	},
	"/assets/star-C4kyo5V6.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"1c9-8f/mvihQ5rkj7ewEb3BWFZh9cmA\"",
		"mtime": "2026-10-13T11:51:13.567Z",
		"size": 457,
		"path": "../public/assets/star-C4kyo5V6.js"
	},
	"/assets/store-DqI7phnZ.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"115b-vMvIXUMznEu7WOKyhF8tv/8s2I8\"",
		"mtime": "2026-10-13T11:51:13.567Z",
		"size": 4443,
		"path": "../public/assets/store-DqI7phnZ.js"
	},
	"/assets/styles-BMZKg8rx.css": {
		"type": "text/css; charset=utf-8",
		"etag": "\"12f8d-P7a2KxGybAz3t3eDTZGVnWfdvsA\"",
		"mtime": "2026-10-13T11:51:13.567Z",
		"size": 77709,
		"path": "../public/assets/styles-BMZKg8rx.css"
	},
	"/assets/ticket-validation-B3kp3rJN.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"7c7-nKXxM7jHaTVJT94GL5w9cokVhjU\"",
		"mtime": "2026-10-13T11:51:13.567Z",
		"size": 1991,
		"path": "../public/assets/ticket-validation-B3kp3rJN.js"
	},
	"/assets/ticket._id-BvFruaBO.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"11e8-sBxHIjld543OSVlCzAUq7bXZiCk\"",
		"mtime": "2026-10-13T11:51:13.567Z",
		"size": 4584,
		"path": "../public/assets/ticket._id-BvFruaBO.js"
	},
	"/assets/types-By0KTKHD.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"149-Cg/e+60xvaFfZUzb32g8ceKdCqU\"",
		"mtime": "2026-10-13T11:51:13.567Z",
		"size": 329,
		"path": "../public/assets/types-By0KTKHD.js"
	},
	"/assets/upload-B-5vtVdN.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"156-DE4JIMFAHt4jxOf45/vAcsiXvC8\"",
		"mtime": "2026-10-13T11:51:13.567Z",
		"size": 342,
		"path": "../public/assets/upload-B-5vtVdN.js"
	},
	"/assets/supabase-PbLzRJf1.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"3ec2f-Sh8lrGJ1CM2m1gZvTmndyoRKgQg\"",
		"mtime": "2026-10-13T11:51:13.567Z",
		"size": 257071,
		"path": "../public/assets/supabase-PbLzRJf1.js"
	},
	"/assets/useNavigate-DT7ghfdY.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"bd-NRw/P+j8Y9+d6YilTDLWWsCfPGM\"",
		"mtime": "2026-10-13T11:51:13.567Z",
		"size": 189,
		"path": "../public/assets/useNavigate-DT7ghfdY.js"
	},
	"/assets/useRouter-Dpb7RwMI.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"2144-OAWOWZt+i/sSs5fMTIk74KvSiew\"",
		"mtime": "2026-10-13T11:51:13.567Z",
		"size": 8516,
		"path": "../public/assets/useRouter-Dpb7RwMI.js"
	},
	"/assets/utils-DojpP95n.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"6a7e-rehYKtt6GcJPoEspFNv2VomMQ30\"",
		"mtime": "2026-10-13T11:51:13.567Z",
		"size": 27262,
		"path": "../public/assets/utils-DojpP95n.js"
	},
	"/assets/x-BwLmlrnu.js": {
		"type": "text/javascript; charset=utf-8",
		"etag": "\"500-eIdtRuzit5zzAOeklFvXKi5NlAU\"",
		"mtime": "2026-10-13T11:51:13.567Z",
		"size": 1280,
		"path": "../public/assets/x-BwLmlrnu.js"
	},
	"/font/Cardot-lxq6q.ttf": {
		"type": "font/ttf",
		"etag": "\"41b8-XAxUL6sO2HHc5E7+gDeY63Y5nCI\"",
		"mtime": "2026-07-24T16:41:00.000Z",
		"size": 16824,
		"path": "../public/font/Cardot-lxq6q.ttf"
	},
	"/font/CardotSemibold-1jzKM.ttf": {
		"type": "font/ttf",
		"etag": "\"435c-XbkKIbms2jf8l/lJSdHds//3wtI\"",
		"mtime": "2026-07-24T16:41:00.000Z",
		"size": 17244,
		"path": "../public/font/CardotSemibold-1jzKM.ttf"
	},
	"/font/Cardot-nAal4.otf": {
		"type": "font/otf",
		"etag": "\"b250-iPuKaNkDVuHtJXZZDoH/KmC99bM\"",
		"mtime": "2026-07-24T16:41:00.000Z",
		"size": 45648,
		"path": "../public/font/Cardot-nAal4.otf"
	},
	"/font/CardotSemibold-R9w6e.otf": {
		"type": "font/otf",
		"etag": "\"b798-ScznACAuU2qWrU6ZCqBUsYH3//w\"",
		"mtime": "2026-07-24T16:41:00.000Z",
		"size": 47e3,
		"path": "../public/font/CardotSemibold-R9w6e.otf"
	},
	"/font/Cavqur-woL5Z.ttf": {
		"type": "font/ttf",
		"etag": "\"2844-zSk2LpKOK6gm407br88ccJKP7pg\"",
		"mtime": "2026-06-13T03:16:12.000Z",
		"size": 10308,
		"path": "../public/font/Cavqur-woL5Z.ttf"
	},
	"/font/CavqurItalic-7OR8A.ttf": {
		"type": "font/ttf",
		"etag": "\"2928-hMWvZGMxy6zCmg+prh0LdkOMdyA\"",
		"mtime": "2026-06-13T03:16:12.000Z",
		"size": 10536,
		"path": "../public/font/CavqurItalic-7OR8A.ttf"
	},
	"/font/info.txt": {
		"type": "text/plain; charset=utf-8",
		"etag": "\"59-wYkxp+/IYNERemP4O4tuaALKu08\"",
		"mtime": "2026-07-24T16:41:00.000Z",
		"size": 89,
		"path": "../public/font/info.txt"
	},
	"/icons/apple-touch-icon.png": {
		"type": "image/png",
		"etag": "\"2fe7-l+TmqS0R4hNlur97V088LPslkGs\"",
		"mtime": "2026-10-11T19:46:25.899Z",
		"size": 12263,
		"path": "../public/icons/apple-touch-icon.png"
	},
	"/icons/icon-192.png": {
		"type": "image/png",
		"etag": "\"3532-3DJ3m0kBZrGdIIYwvP6bn4Zcsio\"",
		"mtime": "2026-10-11T19:46:25.573Z",
		"size": 13618,
		"path": "../public/icons/icon-192.png"
	},
	"/icons/icon-512.png": {
		"type": "image/png",
		"etag": "\"1429a-9hp2Yu83oNIR0zY/teZssNQ6edU\"",
		"mtime": "2026-10-11T19:46:25.759Z",
		"size": 82586,
		"path": "../public/icons/icon-512.png"
	},
	"/icons/maskable-512.png": {
		"type": "image/png",
		"etag": "\"e1d3-umM53rF50uW4rFi317UNhF2LY+A\"",
		"mtime": "2026-10-11T19:46:25.834Z",
		"size": 57811,
		"path": "../public/icons/maskable-512.png"
	},
	"/__grok/icon-180.png": {
		"type": "image/png",
		"etag": "\"834-Xk8vfS0DTFn7ggtkfEduWTcNWGE\"",
		"mtime": "2026-09-19T17:56:00.000Z",
		"size": 2100,
		"path": "../public/__grok/icon-180.png"
	},
	"/font/Gilroy-Font/.DS_Store": {
		"type": "text/plain; charset=utf-8",
		"etag": "\"1804-nFdPgPSFEAHpJS3weMjeevLcG5g\"",
		"mtime": "2026-05-20T02:37:20.000Z",
		"size": 6148,
		"path": "../public/font/Gilroy-Font/.DS_Store"
	},
	"/font/misc/License-Important.txt": {
		"type": "text/plain; charset=utf-8",
		"etag": "\"37d-edfCxqUEREceqw/P7oBemHEyuW4\"",
		"mtime": "2026-06-13T03:16:12.000Z",
		"size": 893,
		"path": "../public/font/misc/License-Important.txt"
	},
	"/font/__MACOSX/._Gilroy-Font": {
		"type": "text/plain; charset=utf-8",
		"etag": "\"bb-Kk5zrVv/MjmbqT3pXXbaKFoEaH4\"",
		"mtime": "2026-05-20T02:37:18.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/._Gilroy-Font"
	},
	"/__grok/install/styles.css": {
		"type": "text/css; charset=utf-8",
		"etag": "\"1a3d-VUsWOMAheo1/P30EqU5qaIkyvIQ\"",
		"mtime": "2026-09-19T17:56:00.000Z",
		"size": 6717,
		"path": "../public/__grok/install/styles.css"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Black-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"2202c-PxYFPvuy+6eOfMNyLi/9i+3bhi0\"",
		"mtime": "2016-07-20T22:05:54.000Z",
		"size": 139308,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Black-Italic.ttf"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Black.ttf": {
		"type": "font/ttf",
		"etag": "\"20354-QdfVPTSuZ9ncVJeavuBPNRQWN0A\"",
		"mtime": "2016-07-20T22:06:18.000Z",
		"size": 131924,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Black.ttf"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Bold-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"24b7c-nSQnErAKoUt232sFJpV2eaDdTxM\"",
		"mtime": "2016-07-20T22:06:36.000Z",
		"size": 150396,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Bold-Italic.ttf"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Extra-Bold-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"23898-P6S4i55VCI1aONitqDcyRSlR9RQ\"",
		"mtime": "2016-07-20T22:06:16.000Z",
		"size": 145560,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Extra-Bold-Italic.ttf"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Bold.ttf": {
		"type": "font/ttf",
		"etag": "\"21828-f+TYz1Ml3Uc2PQ+A/vtArH311aY\"",
		"mtime": "2016-07-20T22:06:40.000Z",
		"size": 137256,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Bold.ttf"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Extra-Bold.ttf": {
		"type": "font/ttf",
		"etag": "\"207b4-6ytwQoleD+mOoCPz5FBI+dFSEn4\"",
		"mtime": "2016-07-20T22:06:28.000Z",
		"size": 133044,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Extra-Bold.ttf"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Heavy-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"2109c-cdUIPjiVwYV9LkxzouZXMQYdQ/k\"",
		"mtime": "2016-07-20T22:06:08.000Z",
		"size": 135324,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Heavy-Italic.ttf"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Heavy.ttf": {
		"type": "font/ttf",
		"etag": "\"1efa0-Pke1lqbMStOsT3k1PEvdyYe8hLw\"",
		"mtime": "2016-07-20T22:06:38.000Z",
		"size": 126880,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Heavy.ttf"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Light-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"28000-Hq0p9AUjAGWD0YE8Cy9QyHIhbtM\"",
		"mtime": "2016-07-20T22:05:46.000Z",
		"size": 163840,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Light-Italic.ttf"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Light.ttf": {
		"type": "font/ttf",
		"etag": "\"23eb8-UQ+uuv9WzotRj8hL3Rrv7vrgC2U\"",
		"mtime": "2016-07-20T22:06:42.000Z",
		"size": 147128,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Light.ttf"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Medium-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"26c50-WZO6WgVVNLe2/nZtBjZQdn5pKaw\"",
		"mtime": "2016-07-20T22:06:24.000Z",
		"size": 158800,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Medium-Italic.ttf"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Medium.ttf": {
		"type": "font/ttf",
		"etag": "\"2316c-1/iTEkvU//eIBead8xOFrhEzaL4\"",
		"mtime": "2016-07-20T22:06:10.000Z",
		"size": 143724,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Medium.ttf"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Regular-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"27f64-hJydWvm5iRW5opYbkjZeeT8bdW4\"",
		"mtime": "2016-07-20T22:06:14.000Z",
		"size": 163684,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Regular-Italic.ttf"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Regular.ttf": {
		"type": "font/ttf",
		"etag": "\"236fc-pzfBk1blDLmlDrZMp0RsgN06o+M\"",
		"mtime": "2016-07-20T22:05:50.000Z",
		"size": 145148,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Regular.ttf"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Semi-Bold-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"256b8-buraqt95dz6GMKq7F6KwuKSLlLU\"",
		"mtime": "2016-07-20T22:06:00.000Z",
		"size": 153272,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Semi-Bold-Italic.ttf"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Semi-Bold.ttf": {
		"type": "font/ttf",
		"etag": "\"2222c-hmOjVuubwjt3aWII90N22vWWh+o\"",
		"mtime": "2016-07-20T22:06:30.000Z",
		"size": 139820,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Semi-Bold.ttf"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Thin-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"288b0-PPxo2rK4eEUfQzSYHo1eKoT8Npg\"",
		"mtime": "2016-07-20T22:06:44.000Z",
		"size": 166064,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Thin-Italic.ttf"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Thin.ttf": {
		"type": "font/ttf",
		"etag": "\"24a4c-r0mYd4zrWO84/z/lRB7saWy5cNw\"",
		"mtime": "2016-07-20T22:05:48.000Z",
		"size": 150092,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Thin.ttf"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Ultra-Light-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"28eb8-WUZUyjMaK4U0np/ja4f9+bhv9Mg\"",
		"mtime": "2016-07-20T22:05:58.000Z",
		"size": 167608,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Ultra-Light-Italic.ttf"
	},
	"/font/Gilroy-Font/TTF/Gilroy-Ultra-Light.ttf": {
		"type": "font/ttf",
		"etag": "\"248bc-HPv6RHwzZVjIqzOJuxEBWt6/dE8\"",
		"mtime": "2016-07-20T22:06:14.000Z",
		"size": 149692,
		"path": "../public/font/Gilroy-Font/TTF/Gilroy-Ultra-Light.ttf"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Black-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"aed4-K7EeRpHzwrZ9d3qHLlwYwM9Fxm4\"",
		"mtime": "2026-05-20T02:36:36.000Z",
		"size": 44756,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Black-Italic.woff2"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Black.woff2": {
		"type": "font/woff2",
		"etag": "\"a860-XBhMcnSGpcbT9bsCbeL3tpP4fjU\"",
		"mtime": "2026-05-20T02:36:26.000Z",
		"size": 43104,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Black.woff2"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Bold-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"b924-aPsSnfo7Qod4NktgpLdjME9svAI\"",
		"mtime": "2026-05-20T02:36:22.000Z",
		"size": 47396,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Bold-Italic.woff2"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Bold.woff2": {
		"type": "font/woff2",
		"etag": "\"ae00-nsN6bPi/7ZMvXbwzeSohsRAHPh0\"",
		"mtime": "2026-05-20T02:36:20.000Z",
		"size": 44544,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Bold.woff2"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Extra-Bold-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"b208-ZK4SOfBC4MIJ8JuFsECjEPP9CF8\"",
		"mtime": "2026-05-20T02:36:26.000Z",
		"size": 45576,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Extra-Bold-Italic.woff2"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Extra-Bold.woff2": {
		"type": "font/woff2",
		"etag": "\"a4c4-S4mHkUshbkyfTlUWean+2NWcWW8\"",
		"mtime": "2026-05-20T02:36:24.000Z",
		"size": 42180,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Extra-Bold.woff2"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Heavy-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"a7fc-FVpBEqJ8wIwxQk19VXuV7tkEj1M\"",
		"mtime": "2026-05-20T02:36:32.000Z",
		"size": 43004,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Heavy-Italic.woff2"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Heavy.woff2": {
		"type": "font/woff2",
		"etag": "\"9e88-RcIWsdd76hTNkZ1jbsDXzQkxB8A\"",
		"mtime": "2026-05-20T02:36:22.000Z",
		"size": 40584,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Heavy.woff2"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Light-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"c01c-NW7ebXh//erEIE7tNnu4XLhibFA\"",
		"mtime": "2026-05-20T02:36:38.000Z",
		"size": 49180,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Light-Italic.woff2"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Light.woff2": {
		"type": "font/woff2",
		"etag": "\"af94-EN2pPY421lltl+DKFhazeg2PZh4\"",
		"mtime": "2026-05-20T02:36:20.000Z",
		"size": 44948,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Light.woff2"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Medium-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"c0b4-NSnlb2S8xuj/0w1Rn8HZetdroXw\"",
		"mtime": "2026-05-20T02:36:24.000Z",
		"size": 49332,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Medium-Italic.woff2"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Medium.woff2": {
		"type": "font/woff2",
		"etag": "\"b1cc-sGBzT1G1Uc92kCPkJG0NGwRkUOw\"",
		"mtime": "2026-05-20T02:36:32.000Z",
		"size": 45516,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Medium.woff2"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Regular-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"bf9c-x6l2uemMPZ9r5jFV7XHOEbEi5dc\"",
		"mtime": "2026-05-20T02:36:30.000Z",
		"size": 49052,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Regular-Italic.woff2"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Regular.woff2": {
		"type": "font/woff2",
		"etag": "\"ad4c-L+JI1i2jdQlbm0N/f0iQJSy3Q4s\"",
		"mtime": "2026-05-20T02:36:36.000Z",
		"size": 44364,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Regular.woff2"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Semi-Bold-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"b9ac-z1/7PevPmxNLZb0SepyOsK3XLIY\"",
		"mtime": "2026-05-20T02:36:34.000Z",
		"size": 47532,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Semi-Bold-Italic.woff2"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Semi-Bold.woff2": {
		"type": "font/woff2",
		"etag": "\"afb0-OIEBC0wsutokKwDYd4Np00WEdt0\"",
		"mtime": "2026-05-20T02:36:22.000Z",
		"size": 44976,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Semi-Bold.woff2"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Thin-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"be18-B+gpX7xJ4OSGTamORDvK6jQ8YAI\"",
		"mtime": "2026-05-20T02:36:18.000Z",
		"size": 48664,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Thin-Italic.woff2"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Thin.woff2": {
		"type": "font/woff2",
		"etag": "\"afa8-/UnGowUx8ysZ7mTSDc+9zLR3tEw\"",
		"mtime": "2026-05-20T02:36:38.000Z",
		"size": 44968,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Thin.woff2"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Ultra-Light-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"c2c0-xczb5g/e7ARSk1RJnKoVIpg4508\"",
		"mtime": "2026-05-20T02:36:34.000Z",
		"size": 49856,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Ultra-Light-Italic.woff2"
	},
	"/font/Gilroy-Font/WOFF2/Gilroy-Ultra-Light.woff2": {
		"type": "font/woff2",
		"etag": "\"b238-y4yXEA9+XzaxbBT4d7oOefD2gg0\"",
		"mtime": "2026-05-20T02:36:32.000Z",
		"size": 45624,
		"path": "../public/font/Gilroy-Font/WOFF2/Gilroy-Ultra-Light.woff2"
	},
	"/font/Mont-Font/OTF/Mont-Black.otf": {
		"type": "font/otf",
		"etag": "\"21db0-XX1b4lyyPRl/NBpd7htUzKYr1l0\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 138672,
		"path": "../public/font/Mont-Font/OTF/Mont-Black.otf"
	},
	"/font/Mont-Font/OTF/Mont-BlackItalic.otf": {
		"type": "font/otf",
		"etag": "\"2fa78-hAJT3cRRA6tse+UUK3lA+9UIJmc\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 195192,
		"path": "../public/font/Mont-Font/OTF/Mont-BlackItalic.otf"
	},
	"/font/Mont-Font/OTF/Mont-Bold.otf": {
		"type": "font/otf",
		"etag": "\"2bb00-hvDhkaNJ8HJR7hqFeB7hI1At1JU\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 178944,
		"path": "../public/font/Mont-Font/OTF/Mont-Bold.otf"
	},
	"/font/Mont-Font/OTF/Mont-BoldItalic.otf": {
		"type": "font/otf",
		"etag": "\"2f51c-wihJ/qtiinQu2Glb0s149Nid/k8\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 193820,
		"path": "../public/font/Mont-Font/OTF/Mont-BoldItalic.otf"
	},
	"/font/Mont-Font/OTF/Mont-Book.otf": {
		"type": "font/otf",
		"etag": "\"2ae80-cssyTsT4lcn/LtnvZa+NILnSB/A\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 175744,
		"path": "../public/font/Mont-Font/OTF/Mont-Book.otf"
	},
	"/font/Mont-Font/OTF/Mont-BookItalic.otf": {
		"type": "font/otf",
		"etag": "\"2ca00-XpN57BZNVUvHtT2WQIwVC1IuJ3w\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 182784,
		"path": "../public/font/Mont-Font/OTF/Mont-BookItalic.otf"
	},
	"/font/Mont-Font/OTF/Mont-ExtraLight.otf": {
		"type": "font/otf",
		"etag": "\"27914-XN7XSgOT1IGCgGZuW9PAzkyNeoo\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 162068,
		"path": "../public/font/Mont-Font/OTF/Mont-ExtraLight.otf"
	},
	"/font/Mont-Font/OTF/Mont-ExtraLightItalic.otf": {
		"type": "font/otf",
		"etag": "\"2fee0-xrX1TBaBsAAvm9sM0PHfWEWEYPc\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 196320,
		"path": "../public/font/Mont-Font/OTF/Mont-ExtraLightItalic.otf"
	},
	"/font/Mont-Font/OTF/Mont-Hairline.otf": {
		"type": "font/otf",
		"etag": "\"20cf4-iunxvY5UEhWkXo+ir29RZL77l8s\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 134388,
		"path": "../public/font/Mont-Font/OTF/Mont-Hairline.otf"
	},
	"/font/Mont-Font/OTF/Mont-HairlineItalic.otf": {
		"type": "font/otf",
		"etag": "\"22b60-fXB5eGlKfGIqmidDhpo/7UXe4D8\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 142176,
		"path": "../public/font/Mont-Font/OTF/Mont-HairlineItalic.otf"
	},
	"/font/Mont-Font/OTF/Mont-Heavy.otf": {
		"type": "font/otf",
		"etag": "\"2ca70-WtyXaDuIy5bFt25EN/YhAynbgj8\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 182896,
		"path": "../public/font/Mont-Font/OTF/Mont-Heavy.otf"
	},
	"/font/Mont-Font/OTF/Mont-HeavyItalic.otf": {
		"type": "font/otf",
		"etag": "\"2fb18-PoUm3iB4Xvyiihwz2V0gzf9OA9Y\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 195352,
		"path": "../public/font/Mont-Font/OTF/Mont-HeavyItalic.otf"
	},
	"/font/Mont-Font/OTF/Mont-Italic.otf": {
		"type": "font/otf",
		"etag": "\"2fb44-eTIoENR5pisS1q7gxsd5qLlPpfU\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 195396,
		"path": "../public/font/Mont-Font/OTF/Mont-Italic.otf"
	},
	"/font/Mont-Font/OTF/Mont-Light.otf": {
		"type": "font/otf",
		"etag": "\"2c6dc-aTijYxsTRjfBw5kYURDtBOwvYUc\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 181980,
		"path": "../public/font/Mont-Font/OTF/Mont-Light.otf"
	},
	"/font/Mont-Font/OTF/Mont-LightItalic.otf": {
		"type": "font/otf",
		"etag": "\"2d2c8-YSbo47UL+5dZi+kyy9Q9vr0U3o4\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 185032,
		"path": "../public/font/Mont-Font/OTF/Mont-LightItalic.otf"
	},
	"/font/Mont-Font/OTF/Mont-Regular.otf": {
		"type": "font/otf",
		"etag": "\"2c504-mxs+ygvOAatHfEcc1S1a+1mHC6w\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 181508,
		"path": "../public/font/Mont-Font/OTF/Mont-Regular.otf"
	},
	"/font/Mont-Font/OTF/Mont-SemiBold.otf": {
		"type": "font/otf",
		"etag": "\"2c74c-MKAxdoKYTzg/IHSqxE4B9pTqB2c\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 182092,
		"path": "../public/font/Mont-Font/OTF/Mont-SemiBold.otf"
	},
	"/font/Mont-Font/OTF/Mont-SemiBoldItalic.otf": {
		"type": "font/otf",
		"etag": "\"2f84c-ysLrEN+BSV5T98usrEDwJ0j//UA\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 194636,
		"path": "../public/font/Mont-Font/OTF/Mont-SemiBoldItalic.otf"
	},
	"/font/Mont-Font/OTF/Mont-Thin.otf": {
		"type": "font/otf",
		"etag": "\"2b634-NKEMwnMiXMCbtivN52R/84Kf/jk\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 177716,
		"path": "../public/font/Mont-Font/OTF/Mont-Thin.otf"
	},
	"/font/Mont-Font/OTF/Mont-ThinItalic.otf": {
		"type": "font/otf",
		"etag": "\"2f680-tJgzFb4N3R7Gf8f+t/f3v4j+uec\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 194176,
		"path": "../public/font/Mont-Font/OTF/Mont-ThinItalic.otf"
	},
	"/font/Mont-Font/TTF/Mont-Black.ttf": {
		"type": "font/ttf",
		"etag": "\"25b14-3+RAZcAXtdqcCz1RrZO/pgP55OI\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 154388,
		"path": "../public/font/Mont-Font/TTF/Mont-Black.ttf"
	},
	"/font/Mont-Font/TTF/Mont-BlackItalic.ttf": {
		"type": "font/ttf",
		"etag": "\"27344-aAg/DsZV4BiH4jSZH+b/gDK1Bio\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 160580,
		"path": "../public/font/Mont-Font/TTF/Mont-BlackItalic.ttf"
	},
	"/font/Mont-Font/TTF/Mont-Bold.ttf": {
		"type": "font/ttf",
		"etag": "\"25ec4-yhcX5xjLOguWI57zT7xu3o3ZSfw\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 155332,
		"path": "../public/font/Mont-Font/TTF/Mont-Bold.ttf"
	},
	"/font/Mont-Font/TTF/Mont-BoldItalic.ttf": {
		"type": "font/ttf",
		"etag": "\"272ac-0SpZyKv3MK0pAeD5r+SCRAvl9Hs\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 160428,
		"path": "../public/font/Mont-Font/TTF/Mont-BoldItalic.ttf"
	},
	"/font/Mont-Font/TTF/Mont-Book.ttf": {
		"type": "font/ttf",
		"etag": "\"26374-x02eaQGNJ2plOlfiLjiAz3aLVMg\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 156532,
		"path": "../public/font/Mont-Font/TTF/Mont-Book.ttf"
	},
	"/font/Mont-Font/TTF/Mont-BookItalic.ttf": {
		"type": "font/ttf",
		"etag": "\"26db0-kRnGwhOlhZiJSNz6tVhJ0KwoTi4\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 159152,
		"path": "../public/font/Mont-Font/TTF/Mont-BookItalic.ttf"
	},
	"/font/Mont-Font/TTF/Mont-ExtraLight.ttf": {
		"type": "font/ttf",
		"etag": "\"26588-2uCOZjiH47JC9NI9Ap6TLtcwX98\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 157064,
		"path": "../public/font/Mont-Font/TTF/Mont-ExtraLight.ttf"
	},
	"/font/Mont-Font/TTF/Mont-ExtraLightItalic.ttf": {
		"type": "font/ttf",
		"etag": "\"270c0-V8nGvz+TDfwG2OO4In0Jeob2f/k\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 159936,
		"path": "../public/font/Mont-Font/TTF/Mont-ExtraLightItalic.ttf"
	},
	"/font/Mont-Font/TTF/Mont-Hairline.ttf": {
		"type": "font/ttf",
		"etag": "\"258d0-celUSzEfG338ckse8KTn9KNrjdY\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 153808,
		"path": "../public/font/Mont-Font/TTF/Mont-Hairline.ttf"
	},
	"/font/Mont-Font/TTF/Mont-HairlineItalic.ttf": {
		"type": "font/ttf",
		"etag": "\"26980-9OOzXX4oeekUc34DrU5FnZmYqDw\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 158080,
		"path": "../public/font/Mont-Font/TTF/Mont-HairlineItalic.ttf"
	},
	"/font/Mont-Font/TTF/Mont-Heavy.ttf": {
		"type": "font/ttf",
		"etag": "\"262cc-C7TdNaTIbSkZd6z8pXIfccMlz1U\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 156364,
		"path": "../public/font/Mont-Font/TTF/Mont-Heavy.ttf"
	},
	"/font/Mont-Font/TTF/Mont-HeavyItalic.ttf": {
		"type": "font/ttf",
		"etag": "\"27624-QNEWuZnJ+zUHzAKusn+MWufOK5Y\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 161316,
		"path": "../public/font/Mont-Font/TTF/Mont-HeavyItalic.ttf"
	},
	"/font/Mont-Font/TTF/Mont-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"26c74-T0WEFSKHulfdSG+mjGgmxzJ3deY\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 158836,
		"path": "../public/font/Mont-Font/TTF/Mont-Italic.ttf"
	},
	"/font/Mont-Font/TTF/Mont-Light.ttf": {
		"type": "font/ttf",
		"etag": "\"262ac-Cmpdx7t2UDVEyJn4cYkroqAXtQU\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 156332,
		"path": "../public/font/Mont-Font/TTF/Mont-Light.ttf"
	},
	"/font/Mont-Font/TTF/Mont-LightItalic.ttf": {
		"type": "font/ttf",
		"etag": "\"27284-aOfDHdXFa5GUH3F2E2xoWZK2y/o\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 160388,
		"path": "../public/font/Mont-Font/TTF/Mont-LightItalic.ttf"
	},
	"/font/Mont-Font/TTF/Mont-Regular.ttf": {
		"type": "font/ttf",
		"etag": "\"25d98-wakZHnHI/AKvUvwOv0wN2z6HIrw\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 155032,
		"path": "../public/font/Mont-Font/TTF/Mont-Regular.ttf"
	},
	"/font/Mont-Font/TTF/Mont-SemiBold.ttf": {
		"type": "font/ttf",
		"etag": "\"25c20-XLHc5kZN2m/UZReiBj91X9CoBAc\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 154656,
		"path": "../public/font/Mont-Font/TTF/Mont-SemiBold.ttf"
	},
	"/font/Mont-Font/TTF/Mont-SemiBoldItalic.ttf": {
		"type": "font/ttf",
		"etag": "\"26e5c-MKB2w85YxTvQLwlKGvQuJhUddM0\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 159324,
		"path": "../public/font/Mont-Font/TTF/Mont-SemiBoldItalic.ttf"
	},
	"/font/Mont-Font/TTF/Mont-Thin.ttf": {
		"type": "font/ttf",
		"etag": "\"26404-6CalGDqQcD2DbRQVATga7YEHKhA\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 156676,
		"path": "../public/font/Mont-Font/TTF/Mont-Thin.ttf"
	},
	"/font/Mont-Font/TTF/Mont-ThinItalic.ttf": {
		"type": "font/ttf",
		"etag": "\"2717c-mDXqkVbBpMzTCMgOTVUmQEAS/rc\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 160124,
		"path": "../public/font/Mont-Font/TTF/Mont-ThinItalic.ttf"
	},
	"/font/Mont-Font/Variable/MontVariable-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"47720-l6EDr1D+WGuDBXsmolvvmtaIUTA\"",
		"mtime": "2026-07-19T20:25:28.000Z",
		"size": 292640,
		"path": "../public/font/Mont-Font/Variable/MontVariable-Italic.ttf"
	},
	"/font/Mont-Font/Variable/MontVariable-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"1c074-kjIkXLQhUR8fsynz+s7CKl3FtEE\"",
		"mtime": "2026-07-19T20:25:30.000Z",
		"size": 114804,
		"path": "../public/font/Mont-Font/Variable/MontVariable-Italic.woff2"
	},
	"/font/Mont-Font/Variable/MontVariable-Regular.ttf": {
		"type": "font/ttf",
		"etag": "\"4497c-oKLhehWZytu6+uAu2NzBkA36yhI\"",
		"mtime": "2026-07-19T20:25:30.000Z",
		"size": 280956,
		"path": "../public/font/Mont-Font/Variable/MontVariable-Regular.ttf"
	},
	"/font/Mont-Font/Variable/MontVariable-Regular.woff2": {
		"type": "font/woff2",
		"etag": "\"1a050-dc+un8vl+YCbx9Bcl5yXG9zjLkU\"",
		"mtime": "2026-07-19T20:25:32.000Z",
		"size": 106576,
		"path": "../public/font/Mont-Font/Variable/MontVariable-Regular.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-Black.woff2": {
		"type": "font/woff2",
		"etag": "\"e78c-mSaVTc2/835iFjrCAaFl4kEvsWE\"",
		"mtime": "2026-07-19T20:25:16.000Z",
		"size": 59276,
		"path": "../public/font/Mont-Font/WOFF2/Mont-Black.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-BlackItalic.woff2": {
		"type": "font/woff2",
		"etag": "\"14b50-2oCabzLIkd/l/k6yWvUSAl16NJw\"",
		"mtime": "2026-07-19T20:25:18.000Z",
		"size": 84816,
		"path": "../public/font/Mont-Font/WOFF2/Mont-BlackItalic.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-Bold.woff2": {
		"type": "font/woff2",
		"etag": "\"12848-KavaYbrJhvn0Gkr4hyEay/d1O9U\"",
		"mtime": "2026-07-19T20:25:18.000Z",
		"size": 75848,
		"path": "../public/font/Mont-Font/WOFF2/Mont-Bold.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-BoldItalic.woff2": {
		"type": "font/woff2",
		"etag": "\"1494c-AUxMYLB7+DhOSuCfZK+J74xpb2I\"",
		"mtime": "2026-07-19T20:25:18.000Z",
		"size": 84300,
		"path": "../public/font/Mont-Font/WOFF2/Mont-BoldItalic.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-Book.woff2": {
		"type": "font/woff2",
		"etag": "\"11d0c-egGXGa+/qFh4V13mGf79MBPmFE8\"",
		"mtime": "2026-07-19T20:25:20.000Z",
		"size": 72972,
		"path": "../public/font/Mont-Font/WOFF2/Mont-Book.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-BookItalic.woff2": {
		"type": "font/woff2",
		"etag": "\"12a3c-QR098kTCXugGd1hBUW+Tgf0jFbI\"",
		"mtime": "2026-07-19T20:25:20.000Z",
		"size": 76348,
		"path": "../public/font/Mont-Font/WOFF2/Mont-BookItalic.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-ExtraLight.woff2": {
		"type": "font/woff2",
		"etag": "\"10264-HDtRZrX9esjR0zR/cKzccQ+HOcU\"",
		"mtime": "2026-07-19T20:25:20.000Z",
		"size": 66148,
		"path": "../public/font/Mont-Font/WOFF2/Mont-ExtraLight.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-ExtraLightItalic.woff2": {
		"type": "font/woff2",
		"etag": "\"14788-DblG2TSyGZxqfpjQessLHmAMTXM\"",
		"mtime": "2026-07-19T20:25:22.000Z",
		"size": 83848,
		"path": "../public/font/Mont-Font/WOFF2/Mont-ExtraLightItalic.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-Hairline.woff2": {
		"type": "font/woff2",
		"etag": "\"d0f0-vdf9RojZsgtfvUN//xRdDibrZBU\"",
		"mtime": "2026-07-19T20:25:22.000Z",
		"size": 53488,
		"path": "../public/font/Mont-Font/WOFF2/Mont-Hairline.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-HairlineItalic.woff2": {
		"type": "font/woff2",
		"etag": "\"e888-KzJaOVWOZeqM0jyqNYhOttuJAMk\"",
		"mtime": "2026-07-19T20:25:22.000Z",
		"size": 59528,
		"path": "../public/font/Mont-Font/WOFF2/Mont-HairlineItalic.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-Heavy.woff2": {
		"type": "font/woff2",
		"etag": "\"13974-akvcYy7CyjpN+44Prg+a5zSoZ0o\"",
		"mtime": "2026-07-19T20:25:22.000Z",
		"size": 80244,
		"path": "../public/font/Mont-Font/WOFF2/Mont-Heavy.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-HeavyItalic.woff2": {
		"type": "font/woff2",
		"etag": "\"14a4c-MloWkdz1ev0MnP6Xbjv91zTxpyc\"",
		"mtime": "2026-07-19T20:25:24.000Z",
		"size": 84556,
		"path": "../public/font/Mont-Font/WOFF2/Mont-HeavyItalic.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"146cc-DDyHNJe/1WKn+z6XtnZIgQWxsMQ\"",
		"mtime": "2026-07-19T20:25:24.000Z",
		"size": 83660,
		"path": "../public/font/Mont-Font/WOFF2/Mont-Italic.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-Light.woff2": {
		"type": "font/woff2",
		"etag": "\"13048-r5SSlRoSJ6VuM+lroVYDswekpv4\"",
		"mtime": "2026-07-19T20:25:24.000Z",
		"size": 77896,
		"path": "../public/font/Mont-Font/WOFF2/Mont-Light.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-LightItalic.woff2": {
		"type": "font/woff2",
		"etag": "\"12d98-MiL/JtiCingUMXdHQyBhZmdWlc0\"",
		"mtime": "2026-07-19T20:25:26.000Z",
		"size": 77208,
		"path": "../public/font/Mont-Font/WOFF2/Mont-LightItalic.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-Regular.woff2": {
		"type": "font/woff2",
		"etag": "\"12f48-0Az3Yk16i6FNC9+Onr3KDlo3heQ\"",
		"mtime": "2026-07-19T20:25:26.000Z",
		"size": 77640,
		"path": "../public/font/Mont-Font/WOFF2/Mont-Regular.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-SemiBold.woff2": {
		"type": "font/woff2",
		"etag": "\"132dc-XZnu45loh65p0wohblEd7V1rcC8\"",
		"mtime": "2026-07-19T20:25:26.000Z",
		"size": 78556,
		"path": "../public/font/Mont-Font/WOFF2/Mont-SemiBold.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-SemiBoldItalic.woff2": {
		"type": "font/woff2",
		"etag": "\"1468c-/aKESAI5mgGKRJ5G6ngZmWIcReA\"",
		"mtime": "2026-07-19T20:25:28.000Z",
		"size": 83596,
		"path": "../public/font/Mont-Font/WOFF2/Mont-SemiBoldItalic.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-Thin.woff2": {
		"type": "font/woff2",
		"etag": "\"11a7c-MT+OYTjmmeEgeAdFdjhJHjwGtnY\"",
		"mtime": "2026-07-19T20:25:28.000Z",
		"size": 72316,
		"path": "../public/font/Mont-Font/WOFF2/Mont-Thin.woff2"
	},
	"/font/Mont-Font/WOFF2/Mont-ThinItalic.woff2": {
		"type": "font/woff2",
		"etag": "\"13f5c-wDQu7niSsltYSpvnuNPNXIgVjjc\"",
		"mtime": "2026-07-19T20:25:28.000Z",
		"size": 81756,
		"path": "../public/font/Mont-Font/WOFF2/Mont-ThinItalic.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/._.DS_Store": {
		"type": "text/plain; charset=utf-8",
		"etag": "\"78-C+1+kMK63pdj+hjx+0RB0x+RyHw\"",
		"mtime": "2026-05-20T02:37:20.000Z",
		"size": 120,
		"path": "../public/font/__MACOSX/Gilroy-Font/._.DS_Store"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Black-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:05:54.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Black-Italic.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Black.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:06:18.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Black.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Bold-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:06:36.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Bold-Italic.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Bold.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:06:40.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Bold.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Extra-Bold-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:06:16.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Extra-Bold-Italic.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Extra-Bold.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:06:28.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Extra-Bold.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Heavy-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:06:08.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Heavy-Italic.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Heavy.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:06:38.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Heavy.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Light-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:05:46.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Light-Italic.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Light.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:06:42.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Light.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Medium-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:06:24.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Medium-Italic.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Medium.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:06:10.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Medium.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Regular-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:06:14.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Regular-Italic.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Regular.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:05:50.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Regular.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Semi-Bold-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:06:00.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Semi-Bold-Italic.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Semi-Bold.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:06:30.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Semi-Bold.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Thin-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:06:44.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Thin-Italic.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Thin.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:05:48.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Thin.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Ultra-Light-Italic.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:05:58.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Ultra-Light-Italic.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Ultra-Light.ttf": {
		"type": "font/ttf",
		"etag": "\"bb-RZdEPs5ARJJAyWSw7B7ie5P96CU\"",
		"mtime": "2016-07-20T22:06:14.000Z",
		"size": 187,
		"path": "../public/font/__MACOSX/Gilroy-Font/TTF/._Gilroy-Ultra-Light.ttf"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Black-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"179-JwZqOd/s+3y2c5wLTl0iRNhU36U\"",
		"mtime": "2026-05-20T02:36:36.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Black-Italic.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Black.woff2": {
		"type": "font/woff2",
		"etag": "\"179-C0HRl0Zwa79rfLuDJhlZ6OjBU0M\"",
		"mtime": "2026-05-20T02:36:26.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Black.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Bold-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"179-91Gf+yJEDqzGGC5fY5wq7pvQGZw\"",
		"mtime": "2026-05-20T02:36:22.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Bold-Italic.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Bold.woff2": {
		"type": "font/woff2",
		"etag": "\"179-Q1vBbdjahMoFbQrWrALInRtNoPs\"",
		"mtime": "2026-05-20T02:36:20.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Bold.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Extra-Bold-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"179-MLfbUDVdhL18UingjfZ3c3APPa0\"",
		"mtime": "2026-05-20T02:36:26.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Extra-Bold-Italic.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Extra-Bold.woff2": {
		"type": "font/woff2",
		"etag": "\"179-PtMBhwhrt+yey81XBVn2QuFKxPY\"",
		"mtime": "2026-05-20T02:36:24.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Extra-Bold.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Heavy-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"179-Qj5hIzuXOU2fYzYOJu/pNUj8Hho\"",
		"mtime": "2026-05-20T02:36:32.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Heavy-Italic.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Heavy.woff2": {
		"type": "font/woff2",
		"etag": "\"179-3dDKfjJtaHS7cWkR4rHyD+wl/dc\"",
		"mtime": "2026-05-20T02:36:22.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Heavy.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Light-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"179-+2rKX+kC5vyucZE7YwikwXaCSV4\"",
		"mtime": "2026-05-20T02:36:38.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Light-Italic.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Light.woff2": {
		"type": "font/woff2",
		"etag": "\"179-+36wg0phImRuOZnv2ZMotOnkzsg\"",
		"mtime": "2026-05-20T02:36:20.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Light.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Medium-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"179-hsPk5pRaGux5GnROor4x6GEFMkM\"",
		"mtime": "2026-05-20T02:36:24.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Medium-Italic.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Medium.woff2": {
		"type": "font/woff2",
		"etag": "\"179-VpL+EMI08JVDU0ldzR3+1PMY2V8\"",
		"mtime": "2026-05-20T02:36:32.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Medium.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Regular-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"179-YR+5b2qkE24M8GYiE8DAENPxkCE\"",
		"mtime": "2026-05-20T02:36:30.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Regular-Italic.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Regular.woff2": {
		"type": "font/woff2",
		"etag": "\"179-19IbiPD6XsQIEoqr9OKsk9SgsXk\"",
		"mtime": "2026-05-20T02:36:36.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Regular.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Semi-Bold-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"179-IqRU//1f4RoA24PCO8mHWLJdwos\"",
		"mtime": "2026-05-20T02:36:34.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Semi-Bold-Italic.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Semi-Bold.woff2": {
		"type": "font/woff2",
		"etag": "\"179-ynCChZjQRWULq8qGy899LkTGBeo\"",
		"mtime": "2026-05-20T02:36:22.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Semi-Bold.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Thin-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"179-ajeLfZPGU8YGJKtJ/Br3RGWEr5Q\"",
		"mtime": "2026-05-20T02:36:18.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Thin-Italic.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Thin.woff2": {
		"type": "font/woff2",
		"etag": "\"179-DbVKlaFRhJOpytSmEsUmX8TghM0\"",
		"mtime": "2026-05-20T02:36:38.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Thin.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Ultra-Light-Italic.woff2": {
		"type": "font/woff2",
		"etag": "\"179-bKmpRD/zWL8DdaHKnoqsvnkx8/k\"",
		"mtime": "2026-05-20T02:36:34.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Ultra-Light-Italic.woff2"
	},
	"/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Ultra-Light.woff2": {
		"type": "font/woff2",
		"etag": "\"179-mRnWyNWFUwqKPYzVq+4gcCqBq1w\"",
		"mtime": "2026-05-20T02:36:32.000Z",
		"size": 377,
		"path": "../public/font/__MACOSX/Gilroy-Font/WOFF2/._Gilroy-Ultra-Light.woff2"
	},
	"/__grok/install/assets/homescreen/glass-puzzle.svg": {
		"type": "image/svg+xml",
		"etag": "\"713-AP2wG8KChAGjse1Fn+f/+vDN+sQ\"",
		"mtime": "2026-09-19T17:56:00.000Z",
		"size": 1811,
		"path": "../public/__grok/install/assets/homescreen/glass-puzzle.svg"
	},
	"/__grok/install/assets/homescreen/glass-share.svg": {
		"type": "image/svg+xml",
		"etag": "\"954-jb3ATcKjqgMOYrA/4w1v21j0Jvg\"",
		"mtime": "2026-09-19T17:56:00.000Z",
		"size": 2388,
		"path": "../public/__grok/install/assets/homescreen/glass-share.svg"
	},
	"/__grok/install/assets/homescreen/logo-grok.svg": {
		"type": "image/svg+xml",
		"etag": "\"423-5mXO+yh9KW40jM3to5JlWPhxNK8\"",
		"mtime": "2026-09-19T17:56:00.000Z",
		"size": 1059,
		"path": "../public/__grok/install/assets/homescreen/logo-grok.svg"
	},
	"/__grok/install/assets/homescreen/ob-ipad.png": {
		"type": "image/png",
		"etag": "\"18dd3-wlRwrpmBImStuiu+4poVz7ANin4\"",
		"mtime": "2026-09-19T17:56:00.000Z",
		"size": 101843,
		"path": "../public/__grok/install/assets/homescreen/ob-ipad.png"
	},
	"/__grok/install/assets/homescreen/ob-phone.png": {
		"type": "image/png",
		"etag": "\"194bc-oZradWHIHO68q2glHU0Gk5ttpWA\"",
		"mtime": "2026-09-19T17:56:00.000Z",
		"size": 103612,
		"path": "../public/__grok/install/assets/homescreen/ob-phone.png"
	},
	"/__grok/install/assets/homescreen/plus.svg": {
		"type": "image/svg+xml",
		"etag": "\"961-sSBPunx/13vbMNAlPxb7UeO3l3A\"",
		"mtime": "2026-09-19T17:56:00.000Z",
		"size": 2401,
		"path": "../public/__grok/install/assets/homescreen/plus.svg"
	}
};
//#endregion
//#region #nitro/virtual/public-assets-node
function readAsset(id) {
	const serverDir = dirname(fileURLToPath(globalThis.__nitro_main__));
	return promises.readFile(resolve(serverDir, public_assets_data_default[id].path));
}
//#endregion
//#region #nitro/virtual/public-assets
var publicAssetBases = {};
function isPublicAssetURL(id = "") {
	if (public_assets_data_default[id]) return true;
	for (const base in publicAssetBases) if (id.startsWith(base)) return true;
	return false;
}
function getAsset(id) {
	return public_assets_data_default[id];
}
//#endregion
//#region node_modules/nitro/dist/runtime/internal/static.mjs
var METHODS = /* @__PURE__ */ new Set(["HEAD", "GET"]);
var EncodingMap = {
	gzip: ".gz",
	br: ".br",
	zstd: ".zst"
};
var static_default = defineHandler((event) => {
	if (event.req.method && !METHODS.has(event.req.method)) return;
	let id = decodePath(withLeadingSlash(withoutTrailingSlash(event.url.pathname)));
	let asset;
	const encodings = [...(event.req.headers.get("accept-encoding") || "").split(",").map((e) => EncodingMap[e.trim()]).filter(Boolean).sort(), ""];
	for (const encoding of encodings) for (const _id of [id + encoding, joinURL(id, "index.html" + encoding)]) {
		const _asset = getAsset(_id);
		if (_asset) {
			asset = _asset;
			id = _id;
			break;
		}
	}
	if (!asset) {
		if (isPublicAssetURL(id)) {
			event.res.headers.delete("Cache-Control");
			throw new HTTPError({ status: 404 });
		}
		return;
	}
	if (encodings.length > 1) event.res.headers.append("Vary", "Accept-Encoding");
	if (event.req.headers.get("if-none-match") === asset.etag) {
		event.res.status = 304;
		event.res.statusText = "Not Modified";
		return "";
	}
	const ifModifiedSinceH = event.req.headers.get("if-modified-since");
	const mtimeDate = new Date(asset.mtime);
	if (ifModifiedSinceH && asset.mtime && new Date(ifModifiedSinceH) >= mtimeDate) {
		event.res.status = 304;
		event.res.statusText = "Not Modified";
		return "";
	}
	if (asset.type) event.res.headers.set("Content-Type", asset.type);
	if (asset.etag && !event.res.headers.has("ETag")) event.res.headers.set("ETag", asset.etag);
	if (asset.mtime && !event.res.headers.has("Last-Modified")) event.res.headers.set("Last-Modified", mtimeDate.toUTCString());
	if (asset.encoding && !event.res.headers.has("Content-Encoding")) event.res.headers.set("Content-Encoding", asset.encoding);
	if (asset.size > 0 && !event.res.headers.has("Content-Length")) event.res.headers.set("Content-Length", asset.size.toString());
	return readAsset(id);
});
var site_default = {
	title: "Yonwa — Expériences culturelles au Bénin",
	description: "Explorez les savoir-faire du Bénin, rencontrez artisans et guides locaux, et réservez une expérience culturelle authentique.",
	type: "website",
	card: "custom",
	color: "0B1220"
};
//#endregion
//#region src/lib/yonwa/data.ts
var img = (id, w = 1400) => `https://images.unsplash.com/${id}?auto=format&fit=crop&w=${w}&q=80`;
var EXPERIENCES = [
	{
		id: "exp-gelede",
		title: "Danse Gèlèdé traditionnelle",
		tagline: "Vibrez au rythme des esprits anciens",
		description: "Découvrez la danse sacrée des masques Gèlèdé, tradition fon transmise depuis des siècles. Adjovi vous accueille dans une cour familiale à Cotonou : maquillage, rythme des tambours, puis initiation aux pas. Une immersion respectueuse, guidée, jamais folklorisée.",
		includes: [
			"Costume d’initiation",
			"Atelier tambour",
			"Tisane d’accueil"
		],
		city: "Cotonou",
		category: "danse",
		guideName: "Adjovi Kponou",
		guideId: "guide-adjovi",
		guideBio: "Danseuse et gardienne du Gèlèdé, Adjovi transmet la tradition dans sa cour depuis quinze ans.",
		images: [
			img("photo-1516450360452-9312f5e86fc7"),
			img("photo-1493225457124-a3eb161ffa5f"),
			img("photo-1489749798305-4fea3ae63d43")
		],
		rating: 4.9,
		reviewCount: 28,
		bookingsCount: 142,
		duration: "2 h",
		groupSize: "4–8 personnes",
		priceFcfa: 15e3,
		latitude: 6.3703,
		longitude: 2.3912
	},
	{
		id: "exp-sculpture",
		title: "Atelier de sculpture sur bois",
		tagline: "Créez votre propre pièce avec un maître",
		description: "Dans l’atelier familial d’Abomey, Foly vous initie à la sculpture béninoise : choix du bois, outils, motifs royaux. Vous repartez avec une pièce commencée de vos mains — pas un souvenir de vitrine.",
		includes: [
			"Bois et outils",
			"Tablier",
			"Votre sculpture"
		],
		city: "Abomey",
		category: "sculpture",
		guideName: "Foly Assogba",
		guideId: "guide-foly",
		guideBio: "Maître sculpteur, troisième génération. Ses pièces ornent des cours royales d’Abomey.",
		images: [
			img("photo-1452860606245-08befc0ff44b"),
			img("photo-1513364776144-60967b0f800f"),
			img("photo-1578926288905-3280a76f26dd")
		],
		rating: 4.8,
		reviewCount: 19,
		bookingsCount: 86,
		duration: "3 h",
		groupSize: "2–6 personnes",
		priceFcfa: 2e4,
		latitude: 7.1829,
		longitude: 1.9911
	},
	{
		id: "exp-sel",
		title: "Sel marin traditionnel",
		tagline: "Le geste millénaire des étangs de Ouidah",
		description: "Suivez Kokou sur les marais salants de la côte. De la récolte au conditionnement, vous comprenez pourquoi le sel de Ouidah a un goût de mer et d’histoire. Matinée en plein air, chapeau conseillé.",
		includes: [
			"Visite des étangs",
			"Dégustation",
			"Sachet de sel"
		],
		city: "Ouidah",
		category: "gastronomie",
		guideName: "Kokou Dansou",
		guideId: "guide-kokou",
		guideBio: "Producteur de sel, héritier d’une lignée de sauniers de la côte.",
		images: [
			img("photo-1507525428034-b723cf961d3e"),
			img("photo-1464037866556-6812c9d1c72e"),
			img("photo-1476514525535-07fb3b4ae5f1")
		],
		rating: 4.7,
		reviewCount: 14,
		bookingsCount: 61,
		duration: "4 h",
		groupSize: "5–15 personnes",
		priceFcfa: 12e3,
		latitude: 6.3667,
		longitude: 2.085
	},
	{
		id: "exp-pagne",
		title: "Couture de pagnes",
		tagline: "Vis l’art du tissu comme un local",
		description: "Nadège ouvre son atelier de Cotonou : choix du pagne, coupe, finitions. Vous apprenez à lire un motif et repartez avec une pièce portable — chemise, pochette ou wrap selon votre niveau.",
		includes: [
			"Tissu pagne",
			"Machine et fil",
			"Votre création"
		],
		city: "Cotonou",
		category: "artisanat",
		guideName: "Nadège Houinsou",
		guideId: "guide-nadege",
		guideBio: "Couturière et styliste, elle habille mariages et scènes depuis 2012.",
		images: [
			img("photo-1594736797933-d0501ba2fe65"),
			img("photo-1489987707025-afc232f7ea0f"),
			img("photo-1445205170230-053b83016050")
		],
		rating: 4.6,
		reviewCount: 11,
		bookingsCount: 74,
		duration: "2 h 30",
		groupSize: "3–8 personnes",
		priceFcfa: 14e3,
		latitude: 6.365,
		longitude: 2.418
	},
	{
		id: "exp-ganvie",
		title: "Pirogue à Ganvié",
		tagline: "La Venise de l’Afrique, au fil de l’eau",
		description: "Toussaint vous embarque au petit matin sur le lac Nokoué. Maisons sur pilotis, marché flottant, filets tendus. Le silence de l’eau, puis les voix. Une lecture du village par quelqu’un qui y est né.",
		includes: [
			"Pirogue privée",
			"Guide local",
			"Pause chez l’habitant"
		],
		city: "Ganvié",
		category: "culture",
		guideName: "Toussaint Hounkpe",
		guideId: "guide-toussaint",
		guideBio: "Piroguier de Ganvié. Il raconte le lac comme on raconte une famille.",
		images: [
			img("photo-1528183429752-a97d0bf99b5a"),
			img("photo-1489392191049-fc10c97e64b6"),
			img("photo-1547471080-7cc2caa01a7e")
		],
		rating: 4.9,
		reviewCount: 41,
		bookingsCount: 210,
		duration: "3 h",
		groupSize: "2–6 personnes",
		priceFcfa: 18e3,
		latitude: 6.4667,
		longitude: 2.4167
	},
	{
		id: "exp-palais",
		title: "Palais royaux d’Abomey",
		tagline: "Mémoire des rois du Dahomey",
		description: "Hélène, historienne et guide certifiée, ouvre les cours palatiales : bas-reliefs, trônes, récits de conquête et de résistance. Une visite lente, précise, loin des groupes pressés.",
		includes: [
			"Billet musée",
			"Récit historique",
			"Pause sous le fromager"
		],
		city: "Abomey",
		category: "culture",
		guideName: "Hélène Agoli",
		guideId: "guide-helene",
		guideBio: "Historienne de l’art, elle travaille avec le musée d’Abomey depuis 2016.",
		images: [
			img("photo-1516026672322-bc52d61a55d5"),
			img("photo-1578662996442-48f60103fc96"),
			img("photo-1547471080-7cc2caa01a7e")
		],
		rating: 4.8,
		reviewCount: 33,
		bookingsCount: 168,
		duration: "2 h 30",
		groupSize: "4–12 personnes",
		priceFcfa: 1e4,
		latitude: 7.185,
		longitude: 1.988
	},
	{
		id: "exp-maquis",
		title: "Cuisine du maquis",
		tagline: "Pâte, sauce d’arachide, poisson braisé",
		description: "Mama Fati vous prend en cuisine dans son maquis de Cotonou. Marché le matin, feu de bois, gestes exacts. Vous déjeunez ce que vous avez cuisiné — et vous emportez les recettes manuscrites.",
		includes: [
			"Marché",
			"Cours",
			"Déjeuner"
		],
		city: "Cotonou",
		category: "gastronomie",
		guideName: "Mama Fati",
		guideId: "guide-fati",
		guideBio: "Cuisinière de maquis, connue pour sa sauce d’arachide et son accueil.",
		images: [
			img("photo-1555939594-58d7cb561ad1"),
			img("photo-1604329760661-e71dc83f8f26"),
			img("photo-1504674900247-0877df9cc836")
		],
		rating: 4.9,
		reviewCount: 52,
		bookingsCount: 231,
		duration: "3 h",
		groupSize: "2–8 personnes",
		priceFcfa: 8e3,
		latitude: 6.372,
		longitude: 2.39
	},
	{
		id: "exp-vodoun",
		title: "Tambours et chants vodoun",
		tagline: "Écouter avant de comprendre",
		description: "À Ouidah, Dossou introduit le rythme vodoun sans spectacle. Vocabulaire des peaux, appels et réponses, puis un cercle de chant. Une porte d’entrée respectueuse, jamais une mise en scène.",
		includes: [
			"Cercle de percussion",
			"Explication des rythmes",
			"Eau de coco"
		],
		city: "Ouidah",
		category: "danse",
		guideName: "Dossou Agbo",
		guideId: "guide-dossou",
		guideBio: "Percussionniste et initiateur. Il enseigne d’abord l’écoute.",
		images: [
			img("photo-1511671782779-c97d3d27a1d4"),
			img("photo-1516450360452-9312f5e86fc7"),
			img("photo-1489749798305-4fea3ae63d43")
		],
		rating: 4.8,
		reviewCount: 22,
		bookingsCount: 97,
		duration: "2 h",
		groupSize: "4–10 personnes",
		priceFcfa: 16e3,
		latitude: 6.363,
		longitude: 2.09
	},
	{
		id: "exp-bronze",
		title: "Bronze de Porto-Novo",
		tagline: "Cire perdue, feu et patience",
		description: "Koffi ouvre la fonderie : modèle en cire, moule, coulée. Vous assistez à une fonte et gravez votre monogramme sur une petite pièce. Chaleur, étincelles, silence concentré.",
		includes: [
			"Démonstration de fonte",
			"Votre bronze",
			"Gants"
		],
		city: "Porto-Novo",
		category: "artisanat",
		guideName: "Koffi Mensah",
		guideId: "guide-koffi",
		guideBio: "Fondeur, formé à la cire perdue. Atelier ouvert aux voyageurs depuis 2018.",
		images: [
			img("photo-1578926288905-3280a76f26dd"),
			img("photo-1452860606245-08befc0ff44b"),
			img("photo-1513364776144-60967b0f800f")
		],
		rating: 4.7,
		reviewCount: 16,
		bookingsCount: 54,
		duration: "3 h",
		groupSize: "2–6 personnes",
		priceFcfa: 22e3,
		latitude: 6.4969,
		longitude: 2.6283
	},
	{
		id: "exp-dantokpa",
		title: "Marché de Dantokpa",
		tagline: "Le plus grand marché d’Afrique de l’Ouest",
		description: "Aïcha vous guide dans le labyrinthe de Dantokpa : pagnes, épices, fétiches, poissons. Elle enseigne à marchander sans offenser, à lire un étal, à rentrer avec ce qu’il faut — pas trop.",
		includes: [
			"Parcours guidé",
			"Dégustation d’épices",
			"Liste d’adresses"
		],
		city: "Cotonou",
		category: "culture",
		guideName: "Aïcha Bio",
		guideId: "guide-aicha",
		guideBio: "Commerçante et guide. Elle connaît Dantokpa allée par allée.",
		images: [
			img("photo-1523805009345-7448845a9e53"),
			img("photo-1464037866556-6812c9d1c72e"),
			img("photo-1594736797933-d0501ba2fe65")
		],
		rating: 4.6,
		reviewCount: 37,
		bookingsCount: 188,
		duration: "2 h",
		groupSize: "2–8 personnes",
		priceFcfa: 6e3,
		latitude: 6.376,
		longitude: 2.433
	},
	{
		id: "exp-poterie",
		title: "Poterie de Sè",
		tagline: "Argile, tour et feu de brousse",
		description: "Yvette vous installe au tour dans le village de potières près d’Abomey. Façonnage, séchage, cuisson. Vous laissez une pièce cuire et repartez avec une autre, déjà née.",
		includes: [
			"Argile",
			"Tour",
			"Pièce à emporter"
		],
		city: "Abomey",
		category: "artisanat",
		guideName: "Yvette Sossou",
		guideId: "guide-yvette",
		guideBio: "Potière de Sè. Elle enseigne le geste avant le décor.",
		images: [
			img("photo-1565193566173-7a0ee3dbe261"),
			img("photo-1452860606245-08befc0ff44b"),
			img("photo-1489392191049-fc10c97e64b6")
		],
		rating: 4.8,
		reviewCount: 13,
		bookingsCount: 47,
		duration: "3 h",
		groupSize: "2–6 personnes",
		priceFcfa: 13e3,
		latitude: 7.17,
		longitude: 1.97
	},
	{
		id: "exp-porte",
		title: "Porte du Non-Retour",
		tagline: "Marcher la mémoire d’Ouidah",
		description: "Pierre conduit la Route des Esclaves jusqu’à la Porte du Non-Retour. Récit documenté, silences, arbres à fétiches. Une visite exigente, nécessaire, tenue avec dignité.",
		includes: [
			"Parcours commenté",
			"Temps de recueillement",
			"Carnet de lecture"
		],
		city: "Ouidah",
		category: "culture",
		guideName: "Pierre Adjovi",
		guideId: "guide-pierre",
		guideBio: "Guide-historien à Ouidah. Il refuse le tourisme de cliché.",
		images: [
			img("photo-1507525428034-b723cf961d3e"),
			img("photo-1516026672322-bc52d61a55d5"),
			img("photo-1476514525535-07fb3b4ae5f1")
		],
		rating: 5,
		reviewCount: 44,
		bookingsCount: 176,
		duration: "2 h 30",
		groupSize: "4–15 personnes",
		priceFcfa: 9e3,
		latitude: 6.318,
		longitude: 2.085
	}
];
var EVENTS = [
	{
		id: "evt-vodoun",
		title: "Festival des Arts Vodoun",
		subtitle: "Ouidah · 10 janvier",
		description: "Processions, danses et autels ouverts. Le rendez-vous annuel qui relie mémoire et création contemporaine sur la Route des Esclaves.",
		city: "Ouidah",
		posterUrl: img("photo-1516450360452-9312f5e86fc7"),
		eventDate: "2027-01-10"
	},
	{
		id: "evt-pirogue",
		title: "Fête de la pirogue",
		subtitle: "Ganvié · 15 octobre",
		description: "Courses sur le lac Nokoué, chants, filets levés. Le village flottant célèbre l’eau qui le porte.",
		city: "Ganvié",
		posterUrl: img("photo-1528183429752-a97d0bf99b5a"),
		eventDate: "2026-10-15"
	},
	{
		id: "evt-carnaval",
		title: "Carnaval de Porto-Novo",
		subtitle: "Porto-Novo · 20 décembre",
		description: "Masques, fanfares et rues colorées de la capitale. Une fête populaire, politique et joyeuse.",
		city: "Porto-Novo",
		posterUrl: img("photo-1523805009345-7448845a9e53"),
		eventDate: "2026-12-20"
	},
	{
		id: "evt-gelede",
		title: "Nuit Gèlèdé",
		subtitle: "Cotonou · 8 novembre",
		description: "Masques, chœurs de femmes, tambours jusqu’à l’aube. Une nuit pour honorer les mères.",
		city: "Cotonou",
		posterUrl: img("photo-1493225457124-a3eb161ffa5f"),
		eventDate: "2026-11-08"
	},
	{
		id: "evt-gastro",
		title: "Semaine de la gastronomie",
		subtitle: "Cotonou · 5 mars",
		description: "Maquis, chefs et productrices. Cinq jours pour goûter le Bénin assiette après assiette.",
		city: "Cotonou",
		posterUrl: img("photo-1555939594-58d7cb561ad1"),
		eventDate: "2027-03-05"
	}
];
EXPERIENCES.map((e) => `${e.id}|${e.title}|${e.city}|${e.category}|${e.priceFcfa}|${e.duration}|${e.guideName}|${e.tagline}`).join("\n");
//#endregion
//#region server/middleware/yonwa-og.ts
/**
* Middleware Nitro (production) : injecte les tags Open Graph de Yonwa dans
* les documents HTML. Remplace l'ancien middleware de la plateforme :
* aucune dépendance externe, aucune télémétrie, aucun script tiers.
*
* Source de vérité : `src/lib/og/site.json` + `public/og.jpg`
* (copiés dans le bundle via l'import ci-dessous — la fonction Vercel ne peut
* pas lire public/ à l'exécution).
*/
var SITE = site_default ?? {};
var SITE_URL = "https://yonwa.korogone.site";
var PUBLIC_EXPERIENCES_URL = `${String("https://wqotcsmbisxsjbybhhdn.supabase.co").replace(/\/$/, "")}/rest/v1/experiences`;
var PUBLIC_EVENTS_URL = `${String("https://wqotcsmbisxsjbybhhdn.supabase.co").replace(/\/$/, "")}/rest/v1/events`;
var PUBLIC_ANON_KEY = String("eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Indxb3Rjc21iaXN4c2pieWJoaGRuIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODI1Nzc3OTksImV4cCI6MjA5ODE1Mzc5OX0.sECEwtPZjyAbfT7pbq9NLIk3Gos1z8fZxNq3V0jQ32A");
var cachedCatalog;
function fallbackCatalog() {
	return {
		experiences: EXPERIENCES.map((experience) => ({
			id: experience.id,
			title: experience.title,
			tagline: experience.tagline,
			description: experience.description,
			city: experience.city,
			guide_id: experience.guideId,
			guide_name: experience.guideName,
			guide_bio: experience.guideBio,
			images: experience.images
		})),
		events: EVENTS.map((event) => ({
			id: event.id,
			title: event.title,
			subtitle: event.subtitle,
			description: event.description,
			poster_url: event.posterUrl,
			event_date: event.eventDate
		}))
	};
}
async function fetchPublicRows(url) {
	if (!PUBLIC_ANON_KEY || !url.startsWith("https://")) return [];
	const response = await fetch(url, {
		headers: {
			apikey: PUBLIC_ANON_KEY,
			authorization: `Bearer ${PUBLIC_ANON_KEY}`
		},
		signal: AbortSignal.timeout(2500)
	});
	if (!response.ok) return [];
	const rows = await response.json();
	return Array.isArray(rows) ? rows : [];
}
async function getPublicCatalog() {
	if (cachedCatalog && cachedCatalog.expiresAt > Date.now()) return cachedCatalog.value;
	const value = Promise.all([fetchPublicRows(`${PUBLIC_EXPERIENCES_URL}?select=id,title,tagline,description,city,guide_id,guide_name,images,created_at&is_active=eq.true&order=created_at.desc`), fetchPublicRows(`${PUBLIC_EVENTS_URL}?select=id,title,subtitle,description,poster_url,event_date,created_at&is_active=eq.true&order=event_date.asc`)]).then(([experiences, events]) => {
		const fallback = fallbackCatalog();
		return {
			experiences: experiences.length ? experiences : fallback.experiences,
			events: events.length ? events : fallback.events
		};
	}).catch(() => fallbackCatalog());
	cachedCatalog = {
		expiresAt: Date.now() + 3e5,
		value
	};
	return value;
}
function xmlEscape(value) {
	return value.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;").replaceAll("\"", "&quot;").replaceAll("'", "&apos;");
}
function sitemapEntry(path, lastmod) {
	const date = lastmod && !Number.isNaN(Date.parse(lastmod)) ? `<lastmod>${new Date(lastmod).toISOString()}</lastmod>` : "";
	return `<url><loc>${xmlEscape(`${SITE_URL}${path}`)}</loc>${date}</url>`;
}
async function sitemapResponse() {
	const catalog = await getPublicCatalog();
	const entries = [
		sitemapEntry("/"),
		sitemapEntry("/explore"),
		sitemapEntry("/series"),
		...catalog.experiences.map((experience) => sitemapEntry(`/experience/${encodeURIComponent(experience.id)}`, experience.created_at)),
		...[...new Map(catalog.experiences.filter((experience) => experience.guide_id).map((experience) => [experience.guide_id, experience])).values()].map((experience) => sitemapEntry(`/artisan/${encodeURIComponent(experience.guide_id)}`, experience.created_at)),
		...catalog.events.map((event) => sitemapEntry(`/event/${encodeURIComponent(event.id)}`, event.created_at))
	];
	return new Response(`<?xml version="1.0" encoding="UTF-8"?><urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">${entries.join("")}</urlset>`, { headers: {
		"content-type": "application/xml; charset=utf-8",
		"cache-control": "public, max-age=0, s-maxage=300, stale-while-revalidate=3600"
	} });
}
async function routeMetadata(path) {
	const match = path.match(/^\/(experience|artisan|event)\/([^/]+)\/?$/);
	const catalog = await getPublicCatalog();
	const fallback = {
		title: String(SITE.title ?? "Yonwa — Expériences culturelles au Bénin"),
		description: String(SITE.description ?? "Découvrez les expériences culturelles du Bénin avec Yonwa."),
		image: `${SITE_URL}/og.jpg`
	};
	if (!match) return fallback;
	const [, kind, rawId] = match;
	let id = rawId;
	try {
		id = decodeURIComponent(rawId);
	} catch {
		return fallback;
	}
	if (kind === "experience") {
		const experience = catalog.experiences.find((item) => item.id === id);
		if (experience) return {
			title: `${experience.title} à ${experience.city ?? "Bénin"} | Yonwa`,
			description: String(experience.tagline || experience.description || fallback.description).slice(0, 200),
			image: experience.images?.[0] || fallback.image
		};
	}
	if (kind === "event") {
		const event = catalog.events.find((item) => item.id === id);
		if (event) return {
			title: `${event.title} | Yonwa`,
			description: String(event.description || event.subtitle || fallback.description).slice(0, 200),
			image: event.poster_url || fallback.image
		};
	}
	if (kind === "artisan") {
		const experience = catalog.experiences.find((item) => item.guide_id === id);
		if (experience) return {
			title: `${experience.guide_name || "Artisan"}, artisan à ${experience.city ?? "Bénin"} | Yonwa`,
			description: String(experience.guide_bio || experience.tagline || fallback.description).slice(0, 200),
			image: experience.images?.[0] || fallback.image
		};
	}
	return fallback;
}
function escapeHtml(value) {
	return value.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;").replaceAll("\"", "&quot;");
}
function ogTags(path, metadata) {
	const title = escapeHtml(metadata.title.trim() || "Yonwa");
	const description = escapeHtml(metadata.description.trim());
	const image = escapeHtml(metadata.image);
	const canonical = `${SITE_URL}${path}`;
	return [
		`<meta name="twitter:card" content="summary_large_image">`,
		`<meta property="og:title" content="${title}">`,
		`<meta property="og:type" content="website">`,
		`<meta property="og:site_name" content="Yonwa">`,
		`<meta property="og:description" content="${description}">`,
		`<meta property="og:image" content="${image}">`,
		`<meta property="og:url" content="${canonical}">`,
		`<link rel="canonical" href="${canonical}">`
	];
}
function missingTags(html, tags) {
	return tags.filter((tag) => {
		const meta = tag.match(/^<meta\s+(name|property)="([^"]+)"/i);
		if (meta) {
			const [, attribute, value] = meta;
			const escaped = value.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
			return !new RegExp(`<meta\\b[^>]*\\b${attribute}=["']${escaped}["']`, "i").test(html);
		}
		if (tag.startsWith("<link rel=\"canonical\"")) return !/<link\b[^>]*\brel=["']canonical["']/i.test(html);
		return true;
	}).join("");
}
function isDocumentPath(path) {
	return !path.startsWith("/api/") && !path.startsWith("/@") && !path.startsWith("/node_modules") && !/\.[a-z0-9]+$/i.test(path);
}
async function yonwaOgMiddleware(event, next) {
	if ((event.req.method ?? "GET").toUpperCase() !== "GET") return next();
	if (event.url.pathname === "/sitemap.xml") return sitemapResponse();
	if (event.url.searchParams.get("install") === "1" && isDocumentPath(event.url.pathname)) return Response.redirect(new URL("/installer", event.url), 302);
	if (!isDocumentPath(event.url.pathname)) return next();
	const result = await next();
	if (!(result instanceof Response) || !result.body || !String(result.headers.get("content-type") ?? "").includes("text/html") || result.headers.get("content-encoding")) return result;
	const metadata = await routeMetadata(event.url.pathname);
	const tags = ogTags(event.url.pathname, metadata);
	const transformed = result.body.pipeThrough(new TransformStream({ transform(chunk, controller) {
		const text = Buffer.from(chunk).toString("utf8");
		controller.enqueue(Buffer.from(text.replace(/<\/head>/i, `${missingTags(text, tags)}</head>`), "utf8"));
	} }));
	const headers = new Headers(result.headers);
	headers.delete("content-length");
	return new Response(transformed, {
		status: result.status,
		statusText: result.statusText,
		headers
	});
}
//#endregion
//#region #nitro/virtual/routing
var findRouteRules = /* @__PURE__ */ (() => {
	const $0 = [{
		name: "headers",
		route: "/assets/**",
		handler: headers,
		options: { "cache-control": "public, max-age=31536000, immutable" }
	}];
	return (m, p) => {
		let r = [];
		if (p.charCodeAt(p.length - 1) === 47) p = p.slice(0, -1) || "/";
		let s = p.split("/");
		if (s.length > 1) {
			if (s[1] === "assets") r.unshift({
				data: $0,
				params: { "_": s.slice(2).join("/") }
			});
		}
		return r;
	};
})();
var _lazy_X4iJHf = defineLazyEventHandler(() => import("./_routes/sitemap.xml.mjs"));
var _lazy_V0NSy0 = defineLazyEventHandler(() => import("./_chunks/renderer-template.mjs"));
var findRoute = /* @__PURE__ */ (() => {
	const $0 = {
		route: "/sitemap.xml",
		method: "get",
		handler: _lazy_X4iJHf
	}, $1 = {
		route: "/**",
		handler: _lazy_V0NSy0
	};
	return (m, p) => {
		if (p.charCodeAt(p.length - 1) === 47) p = p.slice(0, -1) || "/";
		if (p === "/sitemap.xml") {
			if (m === "GET") return { data: $0 };
		}
		let s = p.split("/");
		s.length;
		return {
			data: $1,
			params: { "_": s.slice(1).join("/") }
		};
	};
})();
var globalMiddleware = [toEventHandler(static_default), toEventHandler(yonwaOgMiddleware)].filter(Boolean);
//#endregion
//#region node_modules/nitro/dist/runtime/internal/error/prod.mjs
var errorHandler = (error, event) => {
	const res = defaultHandler(error, event);
	return new NodeResponse(typeof res.body === "string" ? res.body : JSON.stringify(res.body, null, 2), res);
};
function defaultHandler(error, event) {
	const unhandled = error.unhandled ?? !HTTPError.isError(error);
	const { status = 500, statusText = "" } = unhandled ? {} : error;
	if (status === 404) {
		const url = event.url || new URL(event.req.url);
		const baseURL = "/";
		if (/^\/[^/]/.test(baseURL) && !url.pathname.startsWith(baseURL)) return {
			status: 302,
			headers: new Headers({ location: `${baseURL}${url.pathname.slice(1)}${url.search}` })
		};
	}
	const headers = new Headers(unhandled ? {} : error.headers);
	headers.set("content-type", "application/json; charset=utf-8");
	return {
		status,
		statusText,
		headers,
		body: {
			error: true,
			...unhandled ? {
				status,
				unhandled: true
			} : typeof error.toJSON === "function" ? error.toJSON() : {
				status,
				statusText,
				message: error.message
			}
		}
	};
}
//#endregion
//#region #nitro/virtual/error-handler
var errorHandlers = [errorHandler];
async function error_handler_default(error, event) {
	for (const handler of errorHandlers) try {
		const response = await handler(error, event, { defaultHandler });
		if (response) return response;
	} catch (error) {
		console.error(error);
	}
}
//#endregion
//#region #nitro/virtual/app
function createNitroApp() {
	const captureError = (error, errorCtx) => {
		if (errorCtx?.event) {
			const errors = errorCtx.event.req.context?.nitro?.errors;
			if (errors) errors.push({
				error,
				context: errorCtx
			});
		}
	};
	const h3App = createH3App({ onError(error, event) {
		return error_handler_default(error, event);
	} });
	let appHandler = (req) => {
		req.context ||= {};
		req.context.nitro = req.context.nitro || { errors: [] };
		return h3App.fetch(req);
	};
	return {
		fetch: appHandler,
		h3: h3App,
		hooks: void 0,
		captureError
	};
}
function createH3App(config) {
	const h3App = new H3Core(config);
	h3App["~findRoute"] = (event) => findRoute(event.req.method, event.url.pathname);
	h3App["~middleware"].push(...globalMiddleware);
	h3App["~getMiddleware"] = (event, route) => {
		const pathname = event.url.pathname;
		const method = event.req.method;
		const middleware = [];
		const routeRules = getRouteRules(method, pathname);
		event.context.routeRules = routeRules?.routeRules;
		if (routeRules?.routeRuleMiddleware.length) middleware.push(...routeRules.routeRuleMiddleware);
		middleware.push(...h3App["~middleware"]);
		if (route?.data?.middleware?.length) middleware.push(...route.data.middleware);
		return middleware;
	};
	return h3App;
}
//#endregion
//#region node_modules/nitro/dist/runtime/internal/app.mjs
var APP_ID = "default";
function useNitroApp() {
	let instance = useNitroApp._instance;
	if (instance) return instance;
	instance = useNitroApp._instance = createNitroApp();
	globalThis.__nitro__ = globalThis.__nitro__ || {};
	globalThis.__nitro__[APP_ID] = instance;
	return instance;
}
function getRouteRules(method, pathname) {
	const m = findRouteRules(method, pathname);
	if (!m?.length) return { routeRuleMiddleware: [] };
	const routeRules = {};
	for (const layer of m) for (const rule of layer.data) {
		const currentRule = routeRules[rule.name];
		if (currentRule) {
			if (rule.options === false) {
				delete routeRules[rule.name];
				continue;
			}
			if (typeof currentRule.options === "object" && typeof rule.options === "object") currentRule.options = {
				...currentRule.options,
				...rule.options
			};
			else currentRule.options = rule.options;
			currentRule.route = rule.route;
			currentRule.params = {
				...currentRule.params,
				...layer.params
			};
		} else if (rule.options !== false) routeRules[rule.name] = {
			...rule,
			params: layer.params
		};
	}
	const middleware = [];
	const orderedRules = Object.values(routeRules).sort((a, b) => (a.handler?.order || 0) - (b.handler?.order || 0));
	for (const rule of orderedRules) {
		if (rule.options === false || !rule.handler) continue;
		middleware.push(rule.handler(rule));
	}
	return {
		routeRules,
		routeRuleMiddleware: middleware
	};
}
//#endregion
//#region node_modules/nitro/dist/runtime/internal/error/hooks.mjs
function _captureError(error, type) {
	console.error(`[${type}]`, error);
	useNitroApp().captureError?.(error, { tags: [type] });
}
function trapUnhandledErrors() {
	process.on("unhandledRejection", (error) => _captureError(error, "unhandledRejection"));
	process.on("uncaughtException", (error) => _captureError(error, "uncaughtException"));
}
//#endregion
//#region #nitro/virtual/tracing
var tracingSrvxPlugins = [];
//#endregion
//#region node_modules/nitro/dist/presets/node/runtime/node-server.mjs
var _parsedPort = Number.parseInt(process.env.NITRO_PORT ?? process.env.PORT ?? "");
var port = Number.isNaN(_parsedPort) ? 3e3 : _parsedPort;
var host = process.env.NITRO_HOST || process.env.HOST;
var cert = process.env.NITRO_SSL_CERT;
var key = process.env.NITRO_SSL_KEY;
var nitroApp = useNitroApp();
serve({
	port,
	hostname: host,
	tls: cert && key ? {
		cert,
		key
	} : void 0,
	fetch: nitroApp.fetch,
	plugins: [...tracingSrvxPlugins]
});
trapUnhandledErrors();
var node_server_default = {};
//#endregion
export { node_server_default as default };
