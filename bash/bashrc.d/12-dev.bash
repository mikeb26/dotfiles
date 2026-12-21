# Toolchains and SDKs. Print nothing here.

# Go
export GO111MODULE=on
export GOFLAGS=-mod=vendor
export GOTRACEBACK=crash

# Java
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
# No MANPATH: man finds pages beside each PATH directory (../man and
# ../share/man) and in the system directories. To add a directory
# without losing those, start MANPATH with a colon: MANPATH=:/some/man

# .NET
export DOTNET_CLI_TELEMETRY_OPTOUT=1 # stop microsoft from spying

# Pulumi
export PULUMI_SELF_MANAGED_STATE_LOCKING=1
