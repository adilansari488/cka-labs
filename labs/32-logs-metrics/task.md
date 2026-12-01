Namespace `cka-32` runs a few workloads. Write all answers to files in `{{WORK}}`.
(`kubectl top` needs metrics-server: `cluster/addons.sh metrics-server`; metrics appear ~1 min after pods start.)

1. Find the pod in namespace `cka-32` that currently uses the **most CPU** and write only its
   name to `{{WORK}}/top-pod.txt`.
2. Pod `multi` has two containers. Save the logs of its container **audit** (only that container)
   to `{{WORK}}/audit.log`.
3. Pod `crasher` keeps crashing.
   - Save the logs of the **previous** (crashed) container instance to `{{WORK}}/crash.log`.
   - Write the exit code of its last terminated container to `{{WORK}}/exit-code.txt`.
4. Save all events of namespace `cka-32`, sorted by creation time (`.metadata.creationTimestamp`),
   to `{{WORK}}/events.txt` (default table output).
