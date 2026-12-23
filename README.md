# DealDrop pour Firefox et Android

Démonstration universitaire en français. Flutter, Express et SQLite (Node.js 24). La base locale server/dealdrop.sqlite est créée au démarrage. Les anciens comptes MongoDB ne sont pas importés.

## Firefox sous Windows

Installer Flutter avec le support web, Firefox et Node.js 24. À la racine, lancer **.\setup.cmd** une fois, puis **.\start.cmd**. La compilation web peut prendre quelques minutes. Firefox ouvre automatiquement le serveur local sur le port 3000 ou un port libre si celui-ci est indisponible. Le lancement réutilise la compilation existante. Après modification de Flutter, lancer **.\start.cmd --rebuild**. Garder le terminal ouvert. Ctrl+C arrête le serveur.

Cliquer sur **Se connecter** dans Accueil. Pour la première visite, choisir **Pas de compte ? Créer un compte**. Après connexion, **Mon compte** donne accès aux réglages et à la déconnexion. Les alertes web sont visibles dans l’application.

## Android sous Windows

1. Installer Node.js 24 et Flutter avec le SDK Android. Vérifier avec **flutter doctor**. Ouvrir un émulateur Android dans Android Studio.
2. Dans PowerShell à la racine, lancer **.\setup.cmd** pour installer les dépendances.
3. Exécuter **node server/create-admin.js** une fois et conserver le mot de passe affiché pour ayman@dealdrop.local.
4. Lancer **.\start-android.cmd** puis choisir l’émulateur Android si nécessaire. Le serveur écoute sur 127.0.0.1:3000. En mode debug, l’émulateur y accède par 10.0.2.2.
5. Pour un téléphone USB avec débogage autorisé, lancer **node server/server.js** dans un terminal et **adb reverse tcp:3000 tcp:3000** puis **flutter run --dart-define=API_URL=http://127.0.0.1:3000/api** dans un autre.

## Produits et magasins

Dans Accueil, **Local** charge les remises publiées sur Glovo pour les trois premières enseignes de la ville. **Voir les magasins** permet de rechercher et charger un autre commerce. Les pages de magasins sont référencées dans server/retailers.json. Le bouton carte recherche le nom et la ville. Glovo ne fournit pas toujours la succursale exacte.

**En ligne** mélange les offres importées de Jumia, Decathlon, Mapara, UltraPC, Setup Game, Iris.ma et Steam. Les sites sans import sont accessibles via **Tous les sites**. Le filtre Tech inclut les jeux. Les prix Steam en dollars gardent leur devise. Le tri des prix sépare les devises.

Les imports sont déclenchés à la consultation et réutilisés pendant 15 minutes. Le serveur conserve les derniers résultats en SQLite pendant 24 heures pour affichage. Les archives sont signalées et ne déclenchent pas de notifications. Si une page ne fournit pas de remise vérifiable, la source est signalée au lieu de générer des produits. La structure des sites publics peut changer. Les montants et la disponibilité sont à confirmer auprès du vendeur. Une base neuve requiert Internet.

Dans **Réglages**, choisir les catégories et la remise minimale. Le compte synchronise les favoris, les alertes et les préférences. Les sessions durent une heure et expirent au redémarrage du serveur. Le bouton Administration permet de masquer ou réafficher des offres importées. Les alertes fonctionnent lorsque l’application est ouverte.

## Vérification

Depuis server, lancer **npm test**. Si les connexions de test locales sont bloquées, définir **$env:IN_PROCESS='1'** dans PowerShell avant les tests. À la racine, lancer **flutter analyze** et **.\\start.cmd --rebuild** pour reconstruire la version Firefox.

## Test sur un téléphone Android

Transférer DealDrop-test.apk sur un appareil Android 8 ou plus récent avec Android System WebView à jour. Cette version de test utilise la compilation web Flutter dans une WebView. Elle ne teste pas les notifications Android natives. La signature de test est propre à cette version.

Choisir « Continuer en invité » pour parcourir les 325 offres archivées, filtrer par ville et essayer les favoris locaux. Les images distantes, les cartes et les liens externes peuvent nécessiter Internet. Les prix du catalogue embarqué ne se mettent pas à jour.

Pour essayer les comptes et importer de nouvelles offres, connecter le PC et le téléphone au même réseau Wi-Fi privé de confiance. Exécuter test-telephone.cmd sur le PC. Dans DealDrop, saisir l’adresse IPv4 et le code à huit chiffres puis appuyer sur « Se connecter au PC ». Si Windows le demande, limiter l’accès au réseau privé. Le serveur écoute sur le port TCP 3187 pendant le test. Le code autorise cet appareil pendant une heure.

Utiliser uniquement un compte temporaire avec un mot de passe inédit. Les échanges utilisent HTTP local sans chiffrement. Le serveur de test garde ses comptes en mémoire et ne lit pas les comptes de la version bureau. Ctrl+C arrête le serveur et efface les comptes de test.
