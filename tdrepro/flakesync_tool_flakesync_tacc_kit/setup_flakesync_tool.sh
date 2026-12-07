#!/usr/bin/env bash
# RUN ONCE ON THE LOGIN NODE. Builds the FlakeSync Maven plugin and installs it in ~/.m2 (version 1.0-SNAPSHOT).
set -eu
export JAVA_HOME="${JAVA_HOME:-$WORK/tools/jdk8u514-b01}"
export PATH="$JAVA_HOME/bin:$WORK/tools/apache-maven-3.9.6/bin:$PATH"
export MAVEN_OPTS="-Xmx1500m -XX:+UseSerialGC"        # login-node memory limit
mkdir -p "$WORK/tools" && cd "$WORK/tools"
[ -d FlakeSync/.git ] || git clone https://github.com/UT-SE-Research/FlakeSync.git
cd FlakeSync && git log -1 --format='FlakeSync commit %H'
mvn -B install -DskipTests -Dcheckstyle.skip=true
ls ~/.m2/repository/edu/utexas/ece/ 2>/dev/null || ls ~/.m2/repository | head
echo "plugin installed"
