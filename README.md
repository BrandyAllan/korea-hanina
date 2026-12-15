# Korea Hanina

Vitrine responsive et parcours de précommande Vue 3 + TypeScript, avec intégration Supabase et une première vue de gestion des commandes.

## Lancer en local

1. Installer Node.js 20 ou plus récent.
2. `npm install`
3. Copier `.env.example` vers `.env` et renseigner les paramètres Supabase.
4. `npm run dev`

Sans projet Supabase configuré, la vitrine reste consultable. L'envoi d'une vraie commande reste désactivé : aucun paiement ni commande ne sont simulés.

## Supabase

Créer un projet PostgreSQL Supabase, appliquer `supabase/migrations/202612150001_initial.sql` via le SQL Editor ou la CLI Supabase, puis configurer `VITE_SUPABASE_URL` et `VITE_SUPABASE_ANON_KEY`. La clé `service_role` ne doit jamais être placée dans le frontend.

Créer les cinq comptes d'équipe dans **Authentication → Users → Add user**, puis affecter les rôles via SQL en remplaçant les adresses :

```sql
insert into public.profiles(id, display_name)
select id, split_part(email, '@', 1) from auth.users where email = 'admin@exemple.mg';
insert into public.user_roles(user_id, role)
select id, 'super_admin' from auth.users where email = 'admin@exemple.mg';
```

Répéter pour les rôles `manager`, `kitchen`, `pickup` et `delivery`. Une même personne peut avoir plusieurs lignes de rôle. Ne créez les comptes qu'après avoir choisi les adresses réelles de l'équipe et distribuez les mots de passe de manière privée.

La RPC `create_public_order` recalcule les prix et l'acompte en base, contrôle le poids et la date limite en UTC+3, exige une adresse pour la livraison, et enregistre les déclarations Mobile Money en attente. Une référence déjà soumise pour le même opérateur est rejetée. La référence ne valide jamais le paiement. Les commandes, clients et paiements ne sont pas lisibles par les visiteurs anonymes.

## Déploiement

- **Cloudflare Pages** : connecter le dépôt, commande de build `npm run build`, dossier de sortie `dist`; définir les deux variables `VITE_SUPABASE_*` dans les paramètres de build.
- **Nom de domaine** : configurer le domaine et forcer HTTPS dans Cloudflare.
- **Supabase Auth** : ajouter les URL de production et de prévisualisation aux URL autorisées.
- **Région Supabase** : mesurer la latence depuis les réseaux réellement utilisés à Madagascar avant de choisir la région de production.
- **Resend / Turnstile** : pas encore activés dans ce premier livrable. Ils nécessitent les comptes, domaines et secrets de production; ne pas mettre les secrets dans Vite.

## Contenu disponible

- Accueil éditorial, informations produit, dates, récupération/livraison et contacts.
- Panier local multi-dates, quantité libre à partir de 250 g, calcul ariary, frais de livraison, acompte 50 %, contacts Mobile Money et formulaire de déclaration.
- Appel Supabase sécurisé par RPC; suivi des commandes et état de paiement en attente dans la base.
- Connexion Supabase et liste des commandes pour le personnel.
- Schéma PostgreSQL initial, sessions de vente de la campagne fêtes 2026, rôles, RLS, contraintes et index.

La photo du produit n'a pas été fournie : le hero utilise un visuel typographique/illustratif explicitement marqué comme placeholder. Remplacer par une photo authentique via `public/brand/` / `public/images/` quand elle sera disponible. Les sessions ont des dates fixes dans la migration; pour les campagnes suivantes, éditer les lignes avec un compte manager.

## À compléter avant production

Ce dépôt constitue une première version exécutable, mais ne couvre pas encore l'intégralité du cahier des charges : suivi client par token, annulation partielle/remboursement, vues cuisine/récupération/livraison et tournées, vérification de paiement avec historique d'audit, export/étiquettes, notifications Resend/WhatsApp, réglages généraux, anti-bot Turnstile et tests automatisés. Ne pas l'utiliser pour encaisser des commandes réelles avant d'avoir implémenté et vérifié ces opérations. Vérifier également les règles RLS avec un projet de test et les rôles réels.
