# EKS Sandbox Deploy Report

- Timestamp: 2026-06-25T08:38:57.446Z
- AWS region: ap-southeast-1
- Image tag: v0.1.0
- Repo: /d/Xbrain/Phase2/react-ecommerce


### git status --short

```text
 M .gitignore
 M apps/server/package.json
 M apps/server/prisma/seed.ts
 M apps/server/src/app.controller.ts
 M apps/server/src/main.ts
 M apps/server/src/prisma/prisma.service.ts
 M apps/storybook/package.json
 M apps/web/next-env.d.ts
 M package.json
 M packages/design-system/package.json
 M packages/design-system/src/components/Layout/UserMenu/types.ts
 M packages/sdk/package.json
 M pnpm-lock.yaml
?? .dockerignore
?? .vscode/
?? apps/server/Dockerfile
?? apps/server/src/observability/
?? apps/web/Dockerfile
?? docs/EKS_SANDBOX_DEPLOYMENT.md
?? docs/LAST_EKS_DEPLOY_REPORT.md
?? docs/RUN_EKS_SANDBOX_AUTOMATION.md
?? infra/
?? manifests/
?? scripts/build-ai-telemetry-payload.ts
?? scripts/deploy/
?? scripts/ecr-build-push.sh
?? scripts/scenarios/
?? scripts/send-ai-detect.sh
```

Preflight passed.

### terraform init

```text
[0m[1mInitializing modules...[0m
[0m[1mInitializing provider plugins found in the configuration...[0m
- Reusing previous version of hashicorp/local from the dependency lock file
- Reusing previous version of hashicorp/aws from the dependency lock file
- Reusing previous version of hashicorp/random from the dependency lock file
- Using previously-installed hashicorp/local v2.9.0
- Using previously-installed hashicorp/aws v5.100.0
- Using previously-installed hashicorp/random v3.9.0

[0m[1mInitializing the backend...[0m

[0m[1mInitializing provider plugins found in the state...[0m
- Reusing previous version of hashicorp/aws
- Reusing previous version of hashicorp/local
- Reusing previous version of hashicorp/random
- Using previously-installed hashicorp/aws v5.100.0
- Using previously-installed hashicorp/local v2.9.0
- Using previously-installed hashicorp/random v3.9.0


[0m[1m[32mTerraform has been successfully initialized![0m[32m[0m
[0m[32m
You may now begin working with Terraform. Try running "terraform plan" to see
any changes that are required for your infrastructure. All Terraform commands
should now work.

If you ever set or change modules or backend configuration for Terraform,
rerun this command to reinitialize your working directory. If you forget, other
commands will detect it and remind you to do so if necessary.[0m
```

### terraform fmt -recursive

```text
```

### terraform validate

```text
[31m╷[0m[0m
[31m│[0m [0m[1m[31mError: [0m[0m[1mFailed to load plugin schemas[0m
[31m│[0m [0m
[31m│[0m [0m[0mError while loading schemas for plugin components: Failed to obtain
[31m│[0m [0mprovider schema: Could not load the schema for provider
[31m│[0m [0mregistry.terraform.io/hashicorp/aws: failed to retrieve schema from
[31m│[0m [0mprovider "registry.terraform.io/hashicorp/aws": Plugin did not respond: The
[31m│[0m [0mplugin encountered an error, and failed to respond to the
[31m│[0m [0mplugin.(*GRPCProvider).GetProviderSchema call. The plugin logs may contain
[31m│[0m [0mmore details...
[31m╵[0m[0m

Stack trace from the terraform-provider-aws_v5.100.0_x5.exe plugin:

fatal error: runtime: cannot allocate memory
fatal error: runtime: cannot allocate memory

goroutine 3 gp=0xc000284a80 m=11 mp=0xc003a00008 [running]:
runtime.throw({0x1c417e9c?, 0xc73aaa?})
	runtime/panic.go:1073 +0x4d fp=0xc000289d98 sp=0xc000289d68 pc=0xcaf96d
runtime.newArenaMayUnlock()
	runtime/mheap.go:2498 +0x98 fp=0xc000289dc8 sp=0xc000289d98 pc=0xc6cc98
runtime.newMarkBits(0x2aecd388?)
	runtime/mheap.go:2418 +0x125 fp=0xc000289e10 sp=0xc000289dc8 pc=0xc6c965
runtime.(*sweepLocked).sweep(0x2aebc600?, 0x0)
	runtime/mgcsweep.go:683 +0x505 fp=0xc000289f30 sp=0xc000289e10 pc=0xc67605
runtime.sweepone()
	runtime/mgcsweep.go:389 +0xdd fp=0xc000289f80 sp=0xc000289f30 pc=0xc66e1d
runtime.bgsweep(0xc000296000)
	runtime/mgcsweep.go:298 +0xff fp=0xc000289fc8 sp=0xc000289f80 pc=0xc66bff
runtime.gcenable.gowrap1()
	runtime/mgc.go:204 +0x25 fp=0xc000289fe0 sp=0xc000289fc8 pc=0xc5b225
runtime.goexit({})
	runtime/asm_amd64.s:1700 +0x1 fp=0xc000289fe8 sp=0xc000289fe0 pc=0xcb7d81
created by runtime.gcenable in goroutine 1
	runtime/mgc.go:204 +0x66

goroutine 1 gp=0xc000284000 m=nil [select]:
runtime.gopark(0xc0022dfa30?, 0x2?, 0x20?, 0x90?, 0xc0022df7f8?)
	runtime/proc.go:424 +0xce fp=0xc005e0f600 sp=0xc005e0f5e0 pc=0xcafa8e
runtime.selectgo(0xc005e0fa30, 0xc0022df7f4, 0x1?, 0x0, 0xc0022dfa70?, 0x1)
	runtime/select.go:335 +0x7a5 fp=0xc005e0f728 sp=0xc005e0f600 pc=0xc8eba5
github.com/hashicorp/go-plugin.Serve(0xc0000661e0)
	github.com/hashicorp/go-plugin@v1.6.3/server.go:503 +0x1599 fp=0xc005e0fc50 sp=0xc005e0f728 pc=0x11ed819
github.com/hashicorp/terraform-plugin-go/tfprotov5/tf5server.Serve({0x1c463aa1, 0x23}, 0xc0033134e0, {0x0, 0x0, 0x0})
	github.com/hashicorp/terraform-plugin-go@v0.26.0/tfprotov5/tf5server/server.go:316 +0xbb5 fp=0xc005e0fe78 sp=0xc005e0fc50 pc=0x1255f95
main.main()
	github.com/hashicorp/terraform-provider-aws/main.go:41 +0x29d fp=0xc005e0ff50 sp=0xc005e0fe78 pc=0x18cb29dd
runtime.main()
	runtime/proc.go:272 +0x27d fp=0xc005e0ffe0 sp=0xc005e0ff50 pc=0xc7db3d
runtime.goexit({})
	runtime/asm_amd64.s:1700 +0x1 fp=0xc005e0ffe8 sp=0xc005e0ffe0 pc=0xcb7d81

goroutine 2 gp=0xc000284700 m=nil [force gc (idle)]:
runtime.gopark(0x0?, 0x0?, 0x0?, 0x0?, 0x0?)
	runtime/proc.go:424 +0xce fp=0xc000287fa8 sp=0xc000287f88 pc=0xcafa8e
runtime.goparkunlock(...)
	runtime/proc.go:430
runtime.forcegchelper()
	runtime/proc.go:337 +0xb8 fp=0xc000287fe0 sp=0xc000287fa8 pc=0xc7de58
runtime.goexit({})
	runtime/asm_amd64.s:1700 +0x1 fp=0xc000287fe8 sp=0xc000287fe0 pc=0xcb7d81
created by runtime.init.7 in goroutine 1
	runtime/proc.go:325 +0x1a

goroutine 4 gp=0xc000284c40 m=nil [GC scavenge wait]:
runtime.gopark(0x10000?, 0x1e6a4118?, 0x0?, 0x0?, 0x0?)
	runtime/proc.go:424 +0xce fp=0xc00029df78 sp=0xc00029df58 pc=0xcafa8e
runtime.goparkunlock(...)
	runtime/proc.go:430
runtime.(*scavengerState).park(0x2aeb2ce0)
	runtime/mgcscavenge.go:425 +0x49 fp=0xc00029dfa8 sp=0xc00029df78 pc=0xc645c9
runtime.bgscavenge(0xc000296000)
	runtime/mgcscavenge.go:658 +0x59 fp=0xc00029dfc8 sp=0xc00029dfa8 pc=0xc64b59
runtime.gcenable.gowrap2()
	runtime/mgc.go:205 +0x25 fp=0xc00029dfe0 sp=0xc00029dfc8 pc=0xc5b1c5
runtime.goexit({})
	runtime/asm_amd64.s:1700 +0x1 fp=0xc00029dfe8 sp=0xc00029dfe0 pc=0xcb7d81
created by runtime.gcenable in goroutine 1
	runtime/mgc.go:205 +0xa5

goroutine 18 gp=0xc0003b6000 m=nil [finalizer wait]:
runtime.gopark(0x0?, 0x0?, 0x0?, 0x0?, 0x0?)
	runtime/proc.go:424 +0xce fp=0xc000299e20 sp=0xc000299e00 pc=0xcafa8e
runtime.runfinq()
	runtime/mfinal.go:193 +0x107 fp=0xc000299fe0 sp=0xc000299e20 pc=0xc5a2e7
runtime.goexit({})
	runtime/asm_amd64.s:1700 +0x1 fp=0xc000299fe8 sp=0xc000299fe0 pc=0xcb7d81
created by runtime.createfing in goroutine 1
	runtime/mfinal.go:163 +0x3d

goroutine 34 gp=0xc000307340 m=nil [GC worker (idle)]:
runtime.gopark(0xc000296000?, 0xc00028bfd0?, 0xe5?, 0xdb?, 0x2a25b5e0?)
	runtime/proc.go:424 +0xce fp=0xc00028bf38 sp=0xc00028bf18 pc=0xcafa8e
runtime.gcBgMarkWorker(0xc000370460)
	runtime/mgc.go:1412 +0xe9 fp=0xc00028bfc8 sp=0xc00028bf38 pc=0xc5d609
runtime.gcBgMarkStartWorkers.gowrap1()
	runtime/mgc.go:1328 +0x25 fp=0xc00028bfe0 sp=0xc00028bfc8 pc=0xc5d4e5
runtime.goexit({})
	runtime/asm_amd64.s:1700 +0x1 fp=0xc00028bfe8 sp=0xc00028bfe0 pc=0xcb7d81
created by runtime.gcBgMarkStartWorkers in goroutine 1
	runtime/mgc.go:1328 +0x105

goroutine 19 gp=0xc0003b61c0 m=nil [GC worker (idle)]:
runtime.gopark(0x0?, 0x0?, 0x0?, 0x0?, 0x0?)
	runtime/proc.go:424 +0xce fp=0xc00029bf38 sp=0xc00029bf18 pc=0xcafa8e
runtime.gcBgMarkWorker(0xc000370460)
	runtime/mgc.go:1412 +0xe9 fp=0xc00029bfc8 sp=0xc00029bf38 pc=0xc5d609
runtime.gcBgMarkStartWorkers.gowrap1()
	runtime/mgc.go:1328 +0x25 fp=0xc00029bfe0 sp=0xc00029bfc8 pc=0xc5d4e5
runtime.goexit({})
	runtime/asm_amd64.s:1700 +0x1 fp=0xc00029bfe8 sp=0xc00029bfe0 pc=0xcb7d81
created by runtime.gcBgMarkStartWorkers in goroutine 1
	runtime/mgc.go:1328 +0x105


Error: The terraform-provider-aws_v5.100.0_x5.exe plugin crashed!

This is always indicative of a bug within the plugin. It would be immensely
helpful if you could report the crash with the plugin's maintainers so that it
can be fixed. The output above should help diagnose the issue.


## Failure

- Phase: Phase 2 - Terraform apply
- Error: Unexpected error on or near line 54.
- Retry: `bash scripts/deploy/deploy-eks-sandbox.sh`
