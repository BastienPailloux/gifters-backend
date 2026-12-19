# Vérification de la migration des statuts `gift_ideas` (GIF-9)

Migration : `proposed → available`, `buying → reserved`, `bought → bought` (nouveau statut `shared`, atteint en GIF-10).
Réversible ; défaut `available`, NOT NULL.

## Procédure sur un dump anonymisé de prod

1. Restaurer le dump anonymisé dans une base locale, puis `bin/rails db:environment:set`.
2. Avant : `bin/rails gift_ideas:status_report` (noter les comptes `proposed` / `buying` / `bought`, `with_buyer`, `total`).
3. `bin/rails db:migrate`.
4. Après : `bin/rails gift_ideas:status_report` — attendu : `available` = ancien `proposed`, `reserved` = ancien `buying`, `bought` inchangé, `with_buyer` et `total` identiques.
5. `bin/rails db:rollback STEP=2` puis `bin/rails gift_ideas:status_report` — attendu : identique à l'étape 2,
   sauf si le dump contient des statuts NULL : la migration les passe à `available` (NOT NULL), et le
   rollback les ramène en `proposed`, pas en NULL. L'écart `proposed` correspond alors au nombre de NULL
   noté à l'étape 2.
6. Re-migrer (`bin/rails db:migrate`) pour laisser la base à jour.

## Après déploiement

Pendant la fenêtre de déploiement (migration jouée par `postdeploy`, anciens conteneurs encore actifs),
l'ancien code peut encore écrire `proposed` ou `buying`. Une fois le déploiement terminé, une seule fois :

1. `scalingo --region osc-fr1 --app <app> run bin/rails gift_ideas:normalize_legacy_statuses` — convertit
   `proposed → available` et `buying → reserved` (idempotent, ne touche à rien d'autre, ni à `updated_at`),
   et affiche le nombre de lignes converties.
2. `scalingo --region osc-fr1 --app <app> run bin/rails gift_ideas:status_report` — attendu : plus aucun
   `proposed` ni `buying`.
