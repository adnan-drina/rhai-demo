# SonarQube

Checks the code of every change for faults and missing tests, whether a person or an assistant wrote it. A change that misses the quality gate cannot be merged.

> **Status** — Passed validation on the [second cluster](../../README.md#evidence) on 2026-12-30 at `57f6836`. On the first cluster, the quality gate refused a change without tests and accepted it with tests.

## Architecture

[instance/](instance/) runs SonarQube with a PostgreSQL database in the project `sonarqube`. We use plain manifests, because the Helm chart of the vendor adds hooks and settings that this demonstration does not need.

- **The quality gate** is the default of the product, **Sonar way**. New code must have no new issue, tests for 80 percent of its lines and little duplication.
- **Developers see the result in GitLab**, at their merge request, and the details in the log of the pipeline. Only the administrator signs in to SonarQube.
- **All results are in the database.** SonarQube builds its search index again at each start, so it has no volume of its own.

| Written at run time | Why it cannot be in Git |
| --- | --- |
| Secrets `sonarqube-database` and `sonarqube-admin` | They hold passwords. The second replaces the well-known default of the account `admin`. |

The [deployment step](../../../../../deployment/lib/ai-appdev/sonarqube.sh) does this once and changes none of it later.

## Dependencies

The database needs a volume from the class `gp3-csi`. A project brings its own pipeline and its project in SonarQube, as [Coolstore](../../../../../demos/enterprise-development/gitops/coolstore/README.md#from-a-merge-request-to-the-running-application) does.

## Deploy

[Deploy the stage](../../README.md#deploy) `30-delivery`.

## Verify

```bash
./deployment/deploy.sh validate ai-appdev/delivery
```

SonarQube has no Operator here. The [validation of the stage](../../../../../deployment/README.md#validate) shows that SonarQube and its database run and answer their health checks.

**Accepted** — [Open the web page](#operations). After the first pipeline of Coolstore, the project **coolstore-inventory-service** shows a result.

## Operations

- **Open the web page** — SonarQube has no address outside the cluster. Run this command, open `http://localhost:9000` and sign in as `admin` with the password from the Secret `sonarqube-admin`. Stop the command afterwards.

  ```bash
  oc port-forward -n sonarqube service/sonarqube 9000
  ```

- **Administrator** — Use the account `admin` only for administration. If you change its password, change the Secret too.
- **Upgrade** — Change the image after a backup of the database. If the new version needs another schema, SonarQube waits until an administrator opens `/setup` and starts the change.

## Recovery and removal

Argo CD keeps the volume of the database. An interrupted deployment continues with the same command. Without the database, only the history of the analyses is lost, and the next pipeline starts a new one. Removal needs owner approval.

## Product alignment

**SonarQube Community Build 26.9** · Documentation reviewed 2026-12-28

**Target** — Build 26.9.0.129388, approved by the owner on 2026-12-28. It is community software without support from Red Hat.

| Setting | Official section | Design or version constraint | Verification needed | Status |
| --- | --- | --- | --- | --- |
| Database | [Install the database](https://docs.sonarsource.com/sonarqube-community-build/server-installation/installing-the-database) | PostgreSQL 16, in UTF-8 | SonarQube starts and creates its schema. | Passed on 2026-12-29 |
| Container | [Host requirements](https://docs.sonarsource.com/sonarqube-community-build/server-installation/server-host-requirements) | The restricted security profile of OpenShift. The search engine needs limits that the nodes of OpenShift set. | The pod becomes ready without further permissions. | Passed on 2026-12-29 |
| Small changes | [Quality gate](https://docs.sonarsource.com/sonarqube-community-build/project-administration/adjusting-analysis/changing-quality-gate-and-fudge-factor) | The server counts them from its start, because the default ignores missing tests below 20 new lines that a test can cover. The documentation also allows the setting in the pipeline, but this build ignored it there on 2026-12-29. | A small change without a test fails. | Passed on 2026-12-29. A change with 12 such lines and no test failed. Before the server had the setting, the same change passed. |

## Limitations

- **One branch only.** Community Build does not analyze branches or merge requests separately, so each check replaces the last result of its project.
- **Default password for a moment.** Between the start and the deployment step, SonarQube accepts the default password of `admin` inside the cluster. It holds no data at that time.
- **No sign-in for developers.** The owner deferred the [sign-in through GitLab](https://docs.sonarsource.com/sonarqube-community-build/instance-administration/authentication/gitlab/setting-up/) on 2026-12-28. Setting it up without the web page needs an interface that the vendor marks as internal. The [backlog](../../../../../docs/BACKLOG.md) keeps it.
