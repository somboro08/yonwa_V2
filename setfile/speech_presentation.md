# 🎤 Speech de Présentation — Yonwa

**Durée estimée :** 14-15 minutes (10 min speech + 5 min questions)

---

## PARTIE 1 : INTRODUCTION (2 min)

---

### Phrase d'accroche

> « Bonjour à tous, membres du jury. Aujourd'hui, je vais vous présenter **Yonwa** — une application mobile qui a pour ambition de devenir le **"Airbnb de la culture béninoise"**. »

### Le problème

> « Le Bénin regorge de trésors culturels — des ateliers d'artisans à Ouidah, aux rames de Ganvié, en passant par les ceremonies vodoun à Abomey. Pourtant, pour un touriste qui arrive à Cotonou, **trouver et réserver une expérience culturelle authentique reste un véritable parcours du combattant**. Il n'existe pas de plateforme centralisée, fiable, qui connecte directement les voyageurs aux artisans et guides locaux. »

### La solution

> « C'est exactement le problème que **Yonwa** résout. Notre application permet aux **voyageurs** de découvrir, vivre et réserver des expériences culturelles, tout en offrant aux **artisans et guides** un outil numérique pour gérer leur activité. Le nom "Yonwa" évoque la découverte et le partage — c'est l'âme de notre plateforme. »

### Transition vers la demo

> « Avant de rentrer dans les détails techniques, laissez-moi vous montrer l'application en action. Je vais suivre le parcours complet d'un utilisateur, du lancement de l'application jusqu'à la réservation. »

---

## PARTIE 2 : DÉMO DE L'APPLICATION (8-10 min)

---

### 2.1 — Lancement & Vidéo Immersive

**Action :** Ouvrir l'application

> « Commençons par le début. À l'ouverture de l'application, l'utilisateur est accueilli par un **splash screen animé** avec le logo Yonwa. »

**Transition :**

> « Mais ce qui rend l'expérience vraiment immersive, c'est la **vidéo d'introduction plein écran**. Lors de la première utilisation, une vidéo de qualité est diffusée — elle plonge directement l'utilisateur dans l'ambiance culturelle du Bénin. Cette vidéo est entièrement gérable par l'administrateur via un panneau d'administration dédié. »

---

### 2.2 — Onboarding Personnalisé

**Action :** Montrer l'onboarding

> « Une fois la vidéo terminée, l'utilisateur découvre un **onboarding en plusieurs étapes**. On lui demande son profil de voyage — voyageur solo, en couple, en famille ou entre amis — puis ses villes préférées parmi **Cotonou, Ouidah, Porto-Novo, Abomey et Ganvié**, et enfin ses centres d'intérêt : Culture, Artisanat, Arts & Musique, ou Gastronomie. »

**Transition vers l'écran d'accueil :**

> « Ces préférences sont sauvegardées localement et vont **personnaliser entièrement son expérience** sur l'application. Voyons maintenant l'écran d'accueil. »

---

### 2.3 — Écran d'Accueil

**Action :** Montrer l'écran d'accueil

> « Voici l'écran d'accueil. En haut, un **carrousel héro** avec les expériences mises en avant — c'est géré par l'administrateur. En dessous, une section **"Recommandé pour vous"** qui utilise les préférences de l'onboarding pour afficher les expériences les plus pertinentes. Et plus bas, une section **Événements** culturels avec leurs affiches et descriptions. »

**Transition vers l'exploration :**

> « L'utilisateur veut explorer davantage ? C'est ici que l'écran **Découvrir** entre en jeu. »

---

### 2.4 — Écran Découvrir / Recherche

**Action :** Naviguer vers l'écran Explore

> « L'écran Découvrir offre **plusieurs modes de recherche**. L'utilisateur peut filtrer par ville et par catégorie. Il peut chercher par texte libre — le titre, la ville ou la description. Il peut basculer entre une **vue grille** et une **vue liste**. »

**Action :** Activer la vue carte

> « Et voici la **vue carte** avec OpenStreetMap. L'application utilise la géolocalisation pour calculer la distance entre la position de l'utilisateur et chaque expérience. On peut voir les expériences s'afficher directement sur la carte avec leurs marqueurs. »

**Transition vers le détail :**

> « Maintenant, intéressons-nous à une expérience en particulier. Cliquons sur une expérience pour voir sa page de détail. »

---

### 2.5 — Page de Détail d'une Expérience

**Action :** Ouvrir une expérience

> « Voici la page de détail. On retrouve d'abord une **galerie d'images horizontale** avec des indicateurs animés. Si l'expérience contient une vidéo, elle est lue en boucle, en mode muet par défaut. »

**Action :** Descendre la page

> « On trouve ensuite : la **description complète**, la **durée**, la **taille du groupe**, le **prix en FCFA**, le **profil de l'artisan** avec ses autres expériences, les **avis et notes** des utilisateurs précédents — avec un calcul automatique de la note moyenne via un trigger PostgreSQL — et enfin les **expériences similaires**. »

**Action :** Montrer les fonctionnalités interactives

> « L'utilisateur peut **ajouter en favori**, **envoyer un message direct à l'artisan**, ou **lancer l'assistant IA contextuel**. Ce dernier connaît l'expérience en cours et peut répondre aux questions spécifiques. »

**Transition vers la réservation :**

> « L'utilisateur est convaincu ? Passons à la **réservation**. »

---

### 2.6 — Système de Réservation

**Action :** Cliquer sur "Réserver"

> « Le flux de réservation est complet et intuitif. D'abord, l'utilisateur choisit une **date** — jusqu'à un an à l'avance. Ensuite, il sélectionne un **créneau horaire** disponible — géré par l'artisan via son agenda. Puis il définit le **nombre de participants**. »

**Action :** Montrer le récapitulatif

> « Le **prix total est calculé en temps réel** — prix par personne multiplié par le nombre de participants. L'utilisateur choisit ensuite son **mode de paiement** : Orange Money, MTN Mobile Money, ou paiement en espèces. »

**Action :** Confirmer la réservation

> « Après confirmation, un **numéro de référence** est généré. L'utilisateur peut suivre l'état de sa réservation — confirmée, en attente, ou annulée — dans son historique. Il peut aussi **annuler une réservation** si besoin. »

**Transition vers les fonctionnalités IA :**

> « Maintenant, parlons d'une fonctionnalité qui rend Yonwa vraiment unique : son **assistant intelligent**. »

---

### 2.7 — Assistant IA Textuel (Grio)

**Action :** Ouvrir l'assistant IA via le bouton flottant

> « Accessible depuis n'importe quelle page via un bouton flottant, l'assistant IA — qu'on appelle **"Grio"** — permet à l'utilisateur de poser des questions en langage naturel. Il est propulsé par **Mistral AI** en principal, avec **Google Gemini** en fallback. »

**Action :** Poser une question

> « Par exemple : "Quelles expériences me recommandes-tu à Ouidah pour un voyage en famille ?" L'assistant retourne une réponse structurée avec des **puces de suggestion** pour guider la conversation. L'historique est sauvegardé dans Supabase quand l'utilisateur est connecté. »

**Transition vers la voix :**

> « Mais ce qui est encore plus impressionnant, c'est l'**assistant vocal**. »

---

### 2.8 — Assistant Vocal

**Action :** Appuyer sur le micro

> « En appuyant sur le bouton micro, l'utilisateur peut **parler directement à l'application**. L'enregistrement audio est transmis en temps réel via WebSocket à **Deepgram** pour la transcription speech-to-text en français. La réponse de l'IA est ensuite synthétisée en voix via **Deepgram TTS**. »

**Action :** Parler et écouter la réponse

> « L'utilisateur parle, l'application comprend, et **répond à voix haute**. C'est un assistant conversationnel vocal complet — avec une animation de micro pulsant pendant l'enregistrement. »

**Transition vers les fonctionnalités Artisan :**

> « Jusqu'ici, j'ai montré le parcours du voyageur. Maintenant, voyons ce que **Yonwa** offre aux **artisans et guides**. »

---

### 2.9 — Espace Artisan

**Action :** Naviguer vers l'espace artisan

> « Un artisan connecté accède à des fonctionnalités exclusives. D'abord, il peut **publier une expérience** — avec titre, description, ville, catégorie, durée, taille de groupe, prix en FCFA, coordonnées GPS, upload d'images et de vidéos. »

**Action :** Montrer l'agenda

> « Il dispose d'un **agenda** pour gérer ses créneaux de disponibilité — avec des options de récurrence : une fois, hebdomadaire, ou quotidien. C'est ce qui alimente le sélecteur de créneaux vu lors de la réservation. »

**Action :** Montrer le tableau de bord

> « Il peut voir les **réservations entrantes** pour ses expériences, et aussi consulter ses propres réservations en tant que voyageur. Le tout dans une interface à onglets. »

**Transition vers l'admin :**

> « Enfin, pour gérer la plateforme dans sa globalité, Yonwa dispose d'un **panneau d'administration**. »

---

### 2.10 — Panneau d'Administration

**Action :** Ouvrir le panneau admin dans le navigateur

> « Le panneau admin est une application web autonome, construite en HTML, CSS et JavaScript pur, connectée à la même base Supabase. Il offre : »

**Action :** Montrer les différentes sections

> « — La **gestion des utilisateurs** avec leurs rôles.
> — La **gestion des expériences** avec une interface de type Microsoft Store — carrousels horizontaux et grilles par catégorie.
> — La **gestion du carrousel** de l'écran d'accueil — avec des cartes visuelles et réordonnancement.
> — La **gestion des événements** culturels avec upload de poster, description, et galerie média.
> — Et aussi la **gestion des vidéos immersives** d'introduction. »

**Transition vers l'architecture technique :**

> « Maintenant que vous avez vu l'application en action, permettez-moi de vous présenter l'**architecture technique** qui se cache derrière. »

---

## PARTIE 3 : ARCHITECTURE TECHNIQUE (3 min)

---

### Frontend

> « Le frontend est développé en **Flutter** — un framework cross-platform qui nous permet de cibler Android, iOS, Web, et même Desktop avec un seul code source. Pour la gestion d'état, nous utilisons **Riverpod** avec le pattern StateNotifier. La navigation est gérée par **go_router**. Le design est entièrement responsive — avec trois breakpoints : mobile, tablette et desktop — s'adaptant automatiquement à la taille de l'écran. »

### Backend

> « Le backend repose entièrement sur **Supabase** — une plateforme Backend-as-a-Service open source basée sur PostgreSQL. Cela nous donne : une base de données relationnelle avec **Row Level Security** pour la sécurité, un système d'authentification avec email et Google OAuth, un stockage de fichiers pour les images et vidéos, et le système **Realtime** pour les messages en temps réel. »

### Intégrations IA

> « Côté intelligence artificielle, nous avons intégré : **Mistral AI** et **Google Gemini** pour le chat textuel, et **Deepgram** pour la reconnaissance vocale en temps réel et la synthèse vocale. »

### Sécurité

> « La sécurité est assurée par des **politiques RLS** sur toutes les tables — chaque utilisateur ne voit que ses propres données. Les rôles (Voyageur, Artisan, Admin) sont gérés via des flags dans le profil. »

---

## PARTIE 4 : CONCLUSION (1 min)

---

### Résumé

> « Pour résumer, **Yonwa** offre :
> - Une **expérience utilisateur immersive** avec vidéo d'introduction et onboarding personnalisé
> - Une **découverte intelligente** avec recherche, filtres, carte et recommandations IA
> - Un **système de réservation complet** avec paiement mobile
> - Un **assistant IA textuel et vocal** propulsé par Mistral et Deepgram
> - Un **espace artisan** pour publier et gérer ses expériences
> - Un **panneau d'administration** pour piloter la plateforme
> - Une **architecture responsive** qui s'adapte à tous les appareils »

### Vision

> « Yonwa n'est pas qu'une application — c'est un **écosystème** qui connecte les voyageurs du monde entier au cœur de la culture béninoise, tout en donnant aux artisans les outils numériques pour rayonner. »

### Phrase de clôture

> « Je vous remercie pour votre attention. Je suis maintenant disponible pour répondre à vos questions. »

---

## 📋 Ordre de Démonstration Récapitulatif

| Étape | Fonctionnalité | Durée |
|-------|---------------|-------|
| 1 | Splash + Vidéo immersive | 1 min |
| 2 | Onboarding personnalisé | 1 min |
| 3 | Écran d'accueil (carrousel + recommandations + événements) | 1 min |
| 4 | Écran Découvrir (recherche + filtres + carte) | 1 min |
| 5 | Page de détail (galerie + vidéo + avis + favoris) | 1 min |
| 6 | Système de réservation (date + créneau + paiement) | 1 min |
| 7 | Assistant IA textuel (Grio) | 1 min |
| 8 | Assistant vocal (Deepgram) | 1 min |
| 9 | Espace Artisan (publication + agenda + réservations) | 1 min |
| 10 | Panneau d'administration (web) | 1 min |

---

## 📊 Stack Technique Résumée

| Couche | Technologie |
|--------|------------|
| Frontend | Flutter (Dart) |
| State Management | Riverpod |
| Routing | go_router |
| Backend / BaaS | Supabase (PostgreSQL, Auth, Storage, Realtime) |
| IA Chat | Mistral AI + Google Gemini (fallback) |
| IA Voix | Deepgram (STT + TTS) |
| Carte | Flutter Map + OpenStreetMap |
| Admin Panel | HTML / CSS / JavaScript |
| Auth | Email + Google OAuth |
| Sécurité | Row Level Security (RLS) |

---

## 💡 Conseils pour le Jour J

1. **Entraînez-vous** à faire la demo dans l'ordre exact du speech
2. **Ayez du contenu pré-rempli** dans l'app (expériences, artisans, événements)
3. **Testez la connexion internet** avant — surtout pour l'IA et les maps
4. **Préparez un plan B** en cas de problème réseau (mode hors-ligne ou vidéo préenregistrée)
5. **Parlez lentement** et faites des pauses entre chaque section
6. **Regardez le jury** et non l'écran pendant les phases de discours
7. **Gérez le temps** — ne passez pas plus de 10 min sur la demo
