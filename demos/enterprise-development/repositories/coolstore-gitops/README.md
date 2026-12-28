# Coolstore on OpenShift

This project describes what runs in the OpenShift project `coolstore-dev`. The pipeline of **coolstore-inventory-service** writes the image of each merged change into `kustomization.yaml`. People change the rest with a merge request that a Maintainer reviews.

To go back to an earlier version, revert the commit that deployed the new one.
