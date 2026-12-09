# AI reflection

Tool: **Claude (Anthropic)** with the **Superpowers** workflow.

---

## 1. What I used AI for, per task

**1. Version control**
- **AI:** generated `.gitignore`, `.gitattributes`, the pre-commit config, GitHub security settings, the branch ruleset, README templates and ADR 0001.
- **Me:** tested every guardrail by trying to break it.

**2. Docker**
- **AI:** generated the Django app, tests, multi-stage Dockerfile, Compose stack, Gunicorn config and hash-pinned dependencies.
- **Me:** ran the tests and container checks; made ports configurable; found the KEPH rule missing at database level; ran the outage test that exposed stale database connections.

**3. Cloud VM**
- **AI:** designed the VPC, tag-based firewall, IAP + OS Login access and cloud-init; drafted the Terraform and Ansible inventory.
- **Me:** ran every apply and playbook; proved the Nginx fault (404 → reload → 200) before accepting a fix.

**4. Cloud storage**
- **AI:** drafted the bucket Terraform and the CLI demo.
- **Me:** ran the demo and checked every result, including the full bucket policy.

**5. Infrastructure as Code**
- **AI:** drafted the Terraform layout, variable validation, `for_each` IAM pattern and drift check.
- **Me:** applied each change and checked for drift afterwards.

**6. CI/CD**
- **AI:** designed keyless Workload Identity Federation, Artifact Registry and the deploy workflow with smoke test and rollback; drafted the Terraform, Ansible tasks and workflow.
- **Me:** configured GitHub, proved the registry path by hand, watched the first deploy and tested rollback.

**7. SRE**
- **AI:** designed the monitoring stack and alert rules; drafted the monitoring role, dashboard, metrics fix and game-day script.
- **Me:** set up Discord alerts, ran the role, verified targets and exposure, ran the game day and read the alert times.

**Bonus: KVM**
- **AI:** drafted the VM scripts, cloud-init seed and image verification.
- **Me:** rehearsed every Ansible role on the VM and fixed the issues it exposed, with AI, from my output.

---

## 2. Tools and workflow

**Claude (Anthropic) in the Claude app, with the Superpowers workflow:** brainstorming → written design → written plan → guided task-by-task execution with verification.

How it actually ran for me:
- I used the full Superpowers flow (brainstorming, written design, written plan) formally only at the start, for Tasks 1 and 2.
- From Task 3 onwards, AI acted as step-by-step guidance in the chat: it proposed the next step and explained the trade-offs, and I ran it.
- When something failed, I pasted the actual error output and AI diagnosed the problem from that, rather than guessing.

---

## 3. An AI suggestion that improved my work

**AI recommended a single VM instead of managed Cloud SQL.**

- **The suggestion:** Nginx on the host, the app and PostgreSQL in Docker on a persistent disk, and monitoring on the same machine.
- **Why it was better:** more cost-efficient than my original plan of Cloud SQL, which would have needed private networking and the Cloud SQL proxy. It also leaves a clear path to grow: with a second VM, the same image SHA is deployed to staging first and promoted to production after verification, with no rebuild and no environment branches.
- **What I prompted it with:** I gave it my specifications (GCP, Terraform, Ansible and GitHub) and the deadline, asked what architecture it would propose, and asked whether I needed a server for hosting.

---

## 4. AI output that was wrong or incomplete, and how I caught it

**1. An open port in the second firewall layer.**
- **What was wrong:** the cloud-init file AI wrote allowed SSH (port 22) in UFW from anywhere, instead of only from Google's IAP range.
- **How I caught it:** my own verification ran `sudo ufw status` over IAP SSH and showed `22/tcp ALLOW Anywhere` (evidence/task3-ssh-iap.txt).
- **Impact and action:** not exposed, because the GCP firewall only lets the IAP range reach port 22, but the second layer was wider than it should be.

**2. Over-broad read access on the storage bucket.**
- **What was wrong:** the bucket Terraform AI drafted did not account for GCP's automatic legacy bindings, which give every project Viewer read access to the objects.
- **How I caught it:** during the storage demo I printed the full bucket IAM policy, and the `legacyObjectReader` entries for project Viewers were there alongside my own binding ([evidence](evidence/task4-storage-demo.txt)).
- **Impact and action:** for real patient data these bindings should be removed.

---

## 5. Two decisions I made without AI

**1. Testing every guardrail by trying to break it.**
Instead of trusting that `.gitignore`, detect-secrets and the branch ruleset worked because the configuration looked right, I tried to defeat each one: dummy secret files against `.gitignore`, a fake AWS key against detect-secrets, and a `--no-verify` push against the ruleset.
*Why I trusted my judgement:* a guardrail that has never been tested is only an assumption. The test paid off: the `.gitignore` check caught that the file had not actually been saved.

**2. Pasting every file myself instead of letting AI write to my disk.**
I copied each file and command into my own terminal and editor.
*Why I trusted my judgement:* I am the one who has to defend every line, and reading everything as it went onto my machine meant nothing reached the repository that I had not seen. It was slower, but it also let me catch problems along the way, such as long pastes that were corrupted in the terminal and had to be checked before committing.
