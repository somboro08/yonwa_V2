# Pitch Yonwa — L'application qui révolutionne le tourisme culturel au Bénin

---

## L'accroche

> **Yonwa, c'est le Airbnb des expériences culturelles béninoises.**  
> Pas un énième réseau social, pas un guide touristique statique.  
> Une marketplace vivante où chaque artisan, chaque danseur, chaque guide local peut proposer son savoir-faire — et où chaque voyageur peut réserver une immersion authentique en quelques clics.

---

## Le constat

Le Bénin regorge de trésors culturels : la cité lacustre de Ganvié, les palais royaux d'Abomey, l'artisanat vaudou d'Ouidah, la gastronomie locale… Pourtant, il n'existe **aucune plateforme centralisée** qui permette de :

- **Découvrir** ces expériences autrement que par le bouche-à-oreille
- **Réserver** en toute confiance avec un système de paiement transparent
- **Publier** pour les artisans qui n'ont pas de vitrine numérique
- **Avoir un assistant** qui guide le voyageur dans sa découverte

C'est ce vide que Yonwa vient combler.

---

## La solution : Yonwa

Yonwa est une **application mobile et web** (même codebase) qui connecte directement voyageurs et artisans béninois. Elle repose sur trois piliers :

### 1. Une vitrine complète pour les artisans

Chaque artisan ou guide peut :
- **Créer son profil public** avec photo, biographie et badge "Artisan / Guide certifié"
- **Publier ses expériences** avec photos, vidéos, description, prix en FCFA
- **Gérer ses réservations** : voir les demandes entrantes, suivre les statuts (confirmée, en attente, annulée)
- **Recevoir des avis** de la part des voyageurs, construisant ainsi une réputation

### 2. Une expérience voyageur immersive

Le voyageur peut :

**Découvrir sans effort**
- Un **carrousel héros** des expériences tendances dès l'accueil
- Une **carte interactive** pour visualiser toutes les expériences géolocalisées
- Des **filtres par ville et catégorie** (Culture, Artisanat, Arts & Musique, Gastronomie)
- Un **moteur de recherche** textuel
- Un **onboarding personnalisé** qui apprend ses centres d'intérêt et sa ville préférée pour recommander les expériences les plus pertinentes

**Explorer en profondeur**
- Une **page détail** riche : galerie d'images défilables, vidéos, description, durée, taille du groupe
- La possibilité de **liker ses expériences favorites**
- Un aperçu du **profil de l'artisan** et de ses autres expériences
- Des **expériences similaires** suggérées automatiquement

**Réserver en toute confiance**
- Un formulaire de réservation complet avec sélecteur de date (jusqu'à 1 an à l'avance) et compteur de participants
- Un **calcul du total en direct** (prix × participants)
- Un récapitulatif de réservation avec numéro de référence
- La possibilité d'**annuler** depuis l'historique
- Un **système de statuts** visuels (confirmée / en attente / annulée)

**Donner son avis**
- Notation sur 5 étoiles avec commentaire
- Chaque avis contribue à la note publique de l'expérience

---

### 3. Un assistant IA vocal et textuel — une première dans le tourisme béninois

Yonwa intègre **deux assistants intelligents** qui changent radicalement l'expérience utilisateur :

**Assistant textuel (AI Chat)**
- Accessible depuis n'importe quelle page via un bouton dédié
- **Contextualisé** : quand on l'ouvre depuis une expérience, il connaît déjà le contexte et peut répondre aux questions spécifiques
- Suggestions de questions prêtes à l'emploi
- Interface de chat fluide avec historique persistant

**Assistant vocal (Voice Chat)**
- Un simple micro flottant donne accès à une **conversation vocale complète**
- L'utilisateur parle, l'application **transcrit en temps réel** via Deepgram
- La réponse est **générée par IA puis restituée vocalement** (synthèse vocale)
- Idéal pour les utilisateurs qui préfèrent parler plutôt que taper

**Impact concret** : un touriste à Ganvié peut demander vocalement *« Quelles sont les meilleures expériences autour du lac ? »* et obtenir une réponse parlée, avec les suggestions qui s'affichent.

---

### 4. Un tableau de bord administratif complet

Yonwa n'est pas qu'une app mobile. C'est un **écosystème complet** avec une interface d'administration web :
- Gestion des utilisateurs
- CRUD complet des expériences avec upload d'images
- Gestion du carrousel de la page d'accueil (slides avec réordonnancement)
- Activation/désactivation des expériences en un clic
- Interface pensée comme un Microsoft Store : moderne, épurée, efficace

---

## Ce qui fait la différence technique

Yonwa n'est pas un prototype bancal. C'est une **application professionnelle** construite avec des technologies modernes et robustes :

### Architecture

| Composant | Technologie | Pourquoi c'est solide |
|-----------|-------------|----------------------|
| Frontend | **Flutter** (Dart) | Un seul code pour mobile + web + desktop |
| Backend | **Supabase** (PostgreSQL) | Base de données relationnelle, authentification, stockage, RLS — tout en un |
| State management | **Riverpod** | Architecture prévisible, typée, testable |
| Cartographie | **Flutter Map** + OpenStreetMap | Gratuit, open-source, pas de dépendance Google |
| IA | **Gemini API** + **Deepgram** | Assistant textuel + reconnaissance vocale temps réel + synthèse |
| Paiement | FCFA intégré | Prix en devise locale, pas de conversion |

### Chiffres clés de l'architecture

- **11 000+ lignes de code Dart** dans le dossier `lib/`
- **2000+ lignes** pour l'interface d'administration
- **20 providers Riverpod** interconnectés (dont 15 avec invalidation automatique)
- **7 services backend** (expériences, réservations, avis, authentification, stockage, profils, IA)
- **6 modèles de données** avec sérialisation JSON et value equality
- **Thème light/dark** complet avec palette de couleurs personnalisée (17 couleurs)
- **Responsive design** : interface adaptative mobile ↔ desktop (breakpoint 720px)
- **11 providers invalident automatiquement les caches** lors des mutations (création, mise à jour, suppression)

### Fonctionnalités avancées

- **Galerie d'images** avec cache réseau, PageView horizontal et indicateur animé
- **Vidéos** intégrées avec lecteur dédié
- **Pull-to-refresh** sur toutes les listes
- **Skeletons loaders** pendant les chargements
- **Toasts adaptatifs** : snackbar mobile ↔ overlay desktop
- **Bottom sheets adaptatives** : sheet qui monte du bas sur mobile, dialogue centré sur desktop
- **Glassmorphism** : header au fond flouté avec effet de verre
- **Navigation flottante** : bottom nav en forme de pilule avec ombre portée et FAB surélevé
- **Mode démo** : l'application fonctionne avec des données mockées sans backend
- **Notifications et messages** : architecture prête, boutons dans le header

### Sécurité

- **Row Level Security (RLS)** dans Supabase : chaque utilisateur ne voit et ne modifie que ses propres données
- **Authentification double** : email/mot de passe + Google OAuth
- **Stockage isolé** : les images sont uploadées dans des buckets sécurisés
- **Publish validé côté serveur** : création d'expérience via RPC `security definer`

---

## L'impact

### Pour les voyageurs
- Fin de la dépendance aux guides papier et au bouche-à-oreille
- Découverte d'expériences invisibles ailleurs
- Réservation simple, transparente, annulable
- Assistance IA disponible en permanence

### Pour les artisans et guides
- Une vitrine numérique gratuite et professionnelle
- Accès direct à une clientèle nationale et internationale
- Gestion simplifiée des réservations
- Construction d'une réputation publique via les avis

### Pour le Bénin
- Valorisation du patrimoine culturel immatériel
- Création de revenus pour les communautés locales
- Données centralisées sur le tourisme culturel
- Solution 100% souveraine (hébergée sur nos serveurs, pas de GAFAM)

---

## La démo

> *[À adapter selon la démo réelle]*

1. **Accueil** → carrousel des expériences tendances → je choisis une expérience
2. **Détail** → galerie photos, vidéo, avis, artisan → je réserve
3. **Réservation** → formulaire, calcul du prix → confirmation
4. **Assistant IA** → je pose une question vocale : *« Est-ce que cette expérience est adaptée aux enfants ? »* → réponse parlée
5. **Profil artisan** → je publie ma propre expérience avec photos

*Tout cela dans une application responsive, avec un thème sombre disponible, sur mobile ET sur le web.*

---

## Conclusion

**Yonwa n'est pas juste une application. C'est une passerelle entre les voyageurs du monde entier et l'âme culturelle du Bénin.**

C'est un projet techniquement abouti :
- Architecture moderne (Flutter + Supabase + Riverpod + IA)
- Codebase unique mobile/web/desktop
- Fonctionnalités complètes de bout en bout
- Prêt pour la production

C'est un projet à fort impact :
- Économique (revenus pour les artisans)
- Culturel (valorisation du patrimoine)
- Technologique (première plateforme du genre au Bénin)

**Yonwa : Tu découvres, tu vis, tu réserves.**
