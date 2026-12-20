import base64, hashlib, hmac, json, time, urllib.request, uuid, datetime, sys
SECRET=b"test-secret-test-secret-test-secret-32"
B="http://127.0.0.1:18080/v1"
def b64(b): return base64.urlsafe_b64encode(b).rstrip(b"=").decode()
def jwt(sub,email):
    h=b64(json.dumps({"alg":"HS256","typ":"JWT"}).encode())
    p=b64(json.dumps({"sub":sub,"email":email,"role":"authenticated","aud":"authenticated","iss":"https://example.supabase.co/auth/v1","exp":int(time.time())+3600,"session_id":str(uuid.uuid4())}).encode())
    s=b64(hmac.new(SECRET,f"{h}.{p}".encode(),hashlib.sha256).digest())
    return f"{h}.{p}.{s}"
T={"guide":jwt("11111111-1111-1111-1111-111111111111","guide@test.bj"),
   "client":jwt("22222222-2222-2222-2222-222222222222","client@test.bj"),
   "admin":jwt("33333333-3333-3333-3333-333333333333","admin@test.bj")}
fails=0
def call(who,method,path,body=None,raw=False,headers=None):
    req=urllib.request.Request(B+path,method=method,data=json.dumps(body).encode() if body is not None else None)
    req.add_header("Content-Type","application/json")
    if who: req.add_header("Authorization","Bearer "+T[who])
    for k,v in (headers or {}).items(): req.add_header(k,v)
    try:
        r=urllib.request.urlopen(req); data=r.read(); code=r.status
    except urllib.error.HTTPError as e:
        data=e.read(); code=e.code
    if raw: return code,data
    try: return code,json.loads(data) if data else None
    except Exception: return code,data
def check(name,cond,info=None):
    global fails
    print(("OK   " if cond else "FAIL ")+name+("" if cond else f"  -> {info}"))
    if not cond: fails+=1
EXP="aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
tomorrow=(datetime.date.today()+datetime.timedelta(days=2)).isoformat()
day3=(datetime.date.today()+datetime.timedelta(days=3)).isoformat()

c,r=call(None,"GET","/experiences?city=ouidah"); check("liste publique",c==200 and len(r)>=1,(c,r))
c,r=call(None,"GET",f"/experiences/{EXP}"); check("détail public",c==200 and r["title"]=="Visite Ouidah",(c,r))
c,r=call("client","GET","/auth/me"); check("auth/me",c==200,(c,r))
c,r=call("client","POST","/checkout/quote",{"experience_id":EXP,"quantity":2,"coupon_code":"PROMO10"}); check("devis avec promo = 18000",c==200 and r["quote"]["amount"]==18000,(c,r))
c,r=call("client","POST","/checkout/quote",{"experience_id":EXP,"quantity":2,"coupon_code":"NOPE"}); check("promo invalide -> 409",c==409,(c,r))
c,r=call("guide","POST","/slots",{"start_time":"09:00","end_time":"11:00","recurrence":"daily","experience_id":EXP}); check("créer créneau",c==201,(c,r)); SLOT=r.get("id")
c,r=call(None,"GET",f"/artisans/11111111-1111-1111-1111-111111111111/slots?experience_id={EXP}"); check("créneaux à venir",c==200 and len(r)>=1,(c,r))
c,r=call("client","POST","/checkout/tickets",{"experience_id":EXP,"quantity":1,"date":tomorrow,"full_name":"Client Test","phone":"+22990000000","mode":"cash"}); check("sans créneau -> 409",c==409,(c,r))
rid=str(uuid.uuid4())
body={"experience_id":EXP,"quantity":2,"time_slot_id":SLOT,"date":tomorrow,"full_name":"Client Test","phone":"+22990000000","mode":"simulated","request_id":rid}
c,r=call("client","POST","/checkout/tickets",body); check("checkout simulé 201 paid",c==201 and r["status"]=="paid" and r["amount"]==20000,(c,r)); bid=r.get("booking_id")
c,r2=call("client","POST","/checkout/tickets",body); check("rejeu idempotent (même réservation)",c==200 and r2["booking_id"]==bid and r2["replayed"],(c,r2))
c,r=call("client","POST","/checkout/tickets",{**body,"mode":"cash","request_id":str(uuid.uuid4())}); check("créneau déjà pris -> 409",c==409,(c,r))
c,r=call("client","GET",f"/bookings/{bid}/tickets"); check("2 billets émis",c==200 and len(r)==2,(c,r)); tk=r[0] if isinstance(r,list) and r else {}
c,d=call("client","GET",f"/bookings/{bid}/tickets.pdf",raw=True); check("PDF valide",c==200 and d[:5]==b"%PDF-" and b"%%EOF" in d[-10:],(c,d[:50])); open("/tmp/yonwa_t.pdf","wb").write(d)
c,r=call("client","GET","/bookings"); check("mes réservations",c==200 and any(x["id"]==bid for x in r),(c,r))
c,r=call("client","GET","/tickets"); check("mes billets",c==200 and len(r)>=2,(c,r))
c,r=call("client","POST","/tickets/validate",{"qr_token":tk.get("qr_token")}); check("client ne peut pas valider",c==404,(c,r))
c,r=call("guide","POST","/tickets/validate",{"qr_token":tk.get("qr_token")}); check("guide valide",c==200 and r["valid"],(c,r))
c,r=call("guide","POST","/tickets/validate",{"qr_token":tk.get("qr_token")}); check("2e scan refusé",c==200 and not r["valid"] and "déjà" in r["message"],(c,r))
c,r=call("guide","POST","/tickets/validate",{"ticket_code":tk.get("ticket_code","").lower()}); check("par code (déjà utilisé)",c==200 and not r["valid"],(c,r))
c,r=call("guide","GET","/artisan/bookings"); check("réservations de l'artisan",c==200 and any(x["id"]==bid for x in r),(c,r))
c,r=call("guide","GET","/artisan/finance"); check("finance: simulé ne crédite pas",c==200 and r["available_fcfa"]==0 and r["simulated_fcfa"]==20000,(c,r))
c,r=call("client","GET","/artisan/finance"); check("finance interdite au client",c==403,(c,r))
# cash + pending
c,r=call("client","POST","/checkout/tickets",{**body,"date":day3,"mode":"cash","request_id":str(uuid.uuid4())}); check("cash -> pending",c==201 and r["status"]=="pending",(c,r)); cb=r.get("booking_id")
c,r=call("client","POST",f"/bookings/{cb}/cancel"); check("annulation d'une réservation en attente",c==204,(c,r))
c,r=call("client","POST","/checkout/tickets",{**body,"date":day3,"mode":"pending","provider":"kkiapay","request_id":str(uuid.uuid4())}); check("fournisseur indisponible -> 400",c==400,(c,r))
# messagerie
c,r=call("client","POST","/conversations",{"experience_id":EXP}); check("ouvrir conversation",c in (200,201),(c,r)); conv=r.get("id")
c,r=call("client","POST","/conversations",{"experience_id":EXP}); check("conversation retrouvée",c==200 and r["id"]==conv,(c,r))
c,r=call("client","POST",f"/conversations/{conv}/messages",{"content":"Bonjour"}); check("envoyer message",c==201,(c,r))
c,r=call("client","POST",f"/conversations/{conv}/messages",{"content":"Mon billet","ticket_id":tk.get("id")}) ; check("partage de billet (déjà utilisé -> refusé)",c==403,(c,r))
c,r=call("guide","GET",f"/conversations/{conv}/messages"); check("l'artisan lit",c==200 and len(r)>=1,(c,r))
c,r=call("guide","GET","/conversations"); check("liste artisan + non lus",c==200 and r[0]["unread_count"]>=1,(c,r))
c,r=call("guide","POST",f"/conversations/{conv}/read"); check("marquer lu",c==200 and r["marked"]>=1,(c,r))
c,r=call("admin","GET",f"/conversations/{conv}/messages"); check("tiers refusé",c==404,(c,r))
# notifications
c,r=call("guide","GET","/notifications"); check("notifications artisan",c==200 and len(r)>=1,(c,r))
# catalogue artisan
c,r=call("guide","POST","/experiences",{"title":"Atelier batik","city":"Cotonou","price_fcfa":5000,"category":"artisanat"}); check("créer expérience",c==201,(c,r)); eid=r.get("id")
c,r=call("client","PATCH",f"/experiences/{eid}",{"price_fcfa":1}); check("modif par non-propriétaire refusée",c in (403,404),(c,r))
c,r=call("guide","PATCH",f"/experiences/{eid}",{"price_fcfa":6000}); check("modifier expérience",c==200 and r["price_fcfa"]==6000,(c,r))
c,r=call("client","POST","/experiences",{"title":"Hack","city":"X","price_fcfa":1}); check("client ne crée pas d'expérience",c==403,(c,r))
c,r=call("client","POST",f"/experiences/{EXP}/reviews",{"rating":5,"comment":"Top"}); check("avis après achat",c==201,(c,r))
c,r=call("client","PUT",f"/favorites/{EXP}"); check("favori",c==204,(c,r))
c,r=call("client","GET","/favorites"); check("liste favoris",c==200 and len(r)==1,(c,r))
c,r=call("client","PATCH","/profiles/me",{"display_name":"Client Renommé"}); check("profil",c==200 and r["display_name"]=="Client Renommé",(c,r))
# admin
c,r=call("client","GET","/admin/stats"); check("admin interdit",c==403,(c,r))
c,r=call("admin","GET","/admin/stats"); check("stats admin",c==200 and r["paid_bookings"]>=1,(c,r))
c,r=call("admin","POST","/admin/carousel",{"image_url":"https://x.y/c.jpg","title":"Bienvenue"}); check("carrousel admin",c==201,(c,r))
c,r=call(None,"GET","/carousel"); check("carrousel public",c==200 and len(r)>=1,(c,r))
c,r=call("admin","GET","/admin/audit"); check("journal d'audit",c==200 and len(r)>=3,(c,r))
c,r=call("admin","POST","/admin/scratch-cards",{"user_id":"22222222-2222-2222-2222-222222222222"}); check("carte offerte",c==201,(c,r)); sc=r.get("id")
c,r=call("client","POST",f"/scratch-cards/{sc}/reveal"); check("révéler carte",c==200 and r["status"]=="REVEALED",(c,r))
c,r=call("client","POST",f"/scratch-cards/{sc}/reveal"); check("double révélation refusée",c==409,(c,r))
c,r=call(None,"POST","/waitlist",{"first_name":"A","last_name":"B","email":"a@b.co","experience":"x"}); check("liste d'attente",c==202,(c,r))
c,r=call(None,"GET","/payments/providers"); check("fournisseurs de paiement",c==200,(c,r))
print("ÉCHECS:",fails); sys.exit(1 if fails else 0)
