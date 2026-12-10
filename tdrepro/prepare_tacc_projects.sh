#!/usr/bin/env bash
# Clone and prepare the projects needed by the sequential delay injection run (29 tests).
# Run from TDRepro/tdrepro.
#   bash prepare_tacc_projects.sh            # clone + checkout + project fixes (light, login node is fine)
#   bash prepare_tacc_projects.sh --build    # also build every project once to fill ~/.m2 (run in a job, see README)
set -u
cd "$(dirname "$0")"

JDK8_HOME=${JDK8_HOME:-$WORK/tools/jdk8u514-b01}
MAVEN_BIN=${MAVEN_BIN:-$WORK/tools/apache-maven-3.9.6/bin}
export JAVA_HOME=$JDK8_HOME PATH=$JDK8_HOME/bin:$MAVEN_BIN:$PATH
unset JAVA_TOOL_OPTIONS
export MAVEN_OPTS="-Drat.skip=true -Ddependency-check.skip=true"
BUILD=0; [[ ${1:-} == --build ]] && BUILD=1

G=../data/seq_groups
[[ -f $G/g01.csv ]] || { echo "Missing $G/g*.csv (git pull first)"; exit 1; }
mkdir -p projects

# unique slug,sha,module (rrd4j: prepared at 5e0c9c7; task 16 switches commits itself)
tail -q -n +2 $G/g*.csv | cut -d, -f2,3,4 | sort -u | while IFS=, read -r slug sha mod; do
    [[ $slug == rrd4j/rrd4j && $sha != 5e0c9c7* ]] && continue
    d=projects/$slug
    echo "======== $slug @ ${sha:0:7}"
    [[ -d $d/.git ]] || git clone -q "https://github.com/$slug" "$d" || { echo "CLONE FAILED $slug"; continue; }
    git -C "$d" checkout -q -- . 2>/dev/null
    git -C "$d" checkout -q "$sha" || { echo "CHECKOUT FAILED $slug"; continue; }

    case $slug in
      baidu/Jprotobuf-rpc-socket)   # (Yasin) no GPG key: drop the signing plugin
        perl -0pi -e 's#<plugin>\s*(<groupId>org\.apache\.maven\.plugins</groupId>\s*)?<artifactId>maven-gpg-plugin</artifactId>.*?</plugin>##s' "$d/pom.xml"
        echo "  gpg plugin removed" ;;
      apache/dubbo)                 # (Yasin) in-repo BOM must be installed locally
        (cd "$d" && mvn -q install -U -f dubbo-dependencies-bom/pom.xml) && echo "  dubbo BOM installed" ;;
    esac

    if (( BUILD )); then
        (cd "$d" && mvn -q install -pl "$mod" -am -DskipTests > /dev/null 2>&1) \
          && echo "  build OK" || echo "  BUILD FAILED (check: cd $d && mvn install -pl $mod -am -DskipTests)"
    fi
done
echo "done"
