# Internal web-demo delivery

This manual workflow deploys the exact dispatch commit after both existing main push workflows pass. It creates no public port and needs no Cloudflare change. PostgreSQL, Redis, and the existing PostgreSQL/upload volumes are left alone. This is an internal demo, with simulated payments only.

1. Review and merge this change to main; wait for backend and frontend CI.
2. Create the GitHub environment **web-demo**. Restrict deployments to **main**. Add required reviewers if appropriate.
3. Set the environment variable **INSTABOX_MACHINE_ID** to the existing web-demo machine ID. Set the environment secret **INSTABOX_API_KEY** using a separate key with only the permission needed to execute commands in the demo account. Do not reuse the Hermes credential or copy any key into a file, commit or chat. The key permits remote command execution; rotate it if exposed.
4. In Actions, choose **Deploy internal demo → Run workflow → main**. This is manual; pushes do not initiate deployment.

The machine must already contain the existing demo bootstrap and its server-only `.env` under `/data/mirinae-preview-631cad/deploy`. Never check in that file. The script stages commit-tagged images before replacing the API and web containers; it checks loopback HTML and Spring health and attempts to restore the previous API/web images on activation failure. Keep the bootstrap images and prior releases for rollback. This does not reverse database migrations; before adding any, plan backup and application/schema compatibility separately. If the host or command connection fails during deployment, inspect machine state, active images, and health before rerunning. There is no automatic retry or lifecycle change.
