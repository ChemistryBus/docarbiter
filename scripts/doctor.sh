#!/usr/bin/env bash
# doctor.sh — read-only health check for the docarbiter toolchain.
# Never installs, deletes, or edits anything.
set -u

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"

CHECK_CONFLICTS=0
CHECK_UPSTREAM=0
for a in "$@"; do
  case "$a" in
    --check-conflicts) CHECK_CONFLICTS=1 ;;
    --upstream) CHECK_UPSTREAM=1 ;;
    -h|--help)
      cat <<'USAGE'
用法: ./scripts/doctor.sh [--check-conflicts] [--upstream]

检查:
  - core / extra 命令是否存在
  - Python 包版本（期望值从 requirements-core.lock 读取，含 gradio / pillow）
  - Tesseract 中文语言包
  - MinerU 模型目录
  - 当前目录是否有 MinerU blobs/ 或锁文件
  - ~/.agents / ~/.claude / ~/.codex 等目录里的重名技能与双路由器
  - 各 harness 的 docarbiter 形态、是否同源、版本是否落后
  - 可发现技能数（catalog 容量提示，top 与 recursive 两个口径）

选项:
  --upstream  联网比对上游最新版本（复用 check_updates.py --no-github）

退出码: 0 = core 完整；1 = core 缺项
USAGE
      exit 0 ;;
    *) echo "未知参数: $a" >&2; exit 2 ;;
  esac
done

ok=0
missing=0
warn=0

# Recursive SKILL.md count above which harness catalogs started trimming
# descriptions in testing (MiniMax showed "descriptions were shortened" at ~5xx
# discoverable, while ~150 stayed intact). Judge on the recursive count.
CATALOG_BUDGET=200

row() { printf "%-26s %-10s %s\n" "$1" "$2" "$3"; }

echo "== docarbiter doctor =="
echo
printf "%-26s %-10s %s\n" "检查项" "状态" "详情"
printf "%-26s %-10s %s\n" "------" "----" "----"

check_cmd() {
  local name="$1" required="$2" hint="$3"
  if command -v "$name" >/dev/null 2>&1; then
    row "$name" "OK" "$(command -v "$name")"
    ok=$((ok + 1))
  else
    if [ "$required" = "1" ]; then
      row "$name" "MISSING" "$hint"
      missing=$((missing + 1))
    else
      row "$name" "optional" "$hint"
      warn=$((warn + 1))
    fi
  fi
}

check_pkg() {
  local pkg="$1" required="$2" expected="${3:-}"
  local ver
  ver="$(python3 -c "import importlib.metadata as m; print(m.version('$pkg'))" 2>/dev/null || true)"
  if [ -n "$ver" ]; then
    if [ -n "$expected" ] && [ "$ver" != "$expected" ]; then
      row "py:$pkg" "WARN" "$ver (lock $expected); pip install '$pkg==$expected'"
      warn=$((warn + 1))
    else
      row "py:$pkg" "OK" "$ver"
      ok=$((ok + 1))
    fi
  else
    if [ "$required" = "1" ]; then
      row "py:$pkg" "MISSING" "pip install $pkg"
      missing=$((missing + 1))
    else
      row "py:$pkg" "optional" "pip install $pkg"
      warn=$((warn + 1))
    fi
  fi
}

# requirements-core.lock is the single source of truth for core versions.
# doctor must not keep a second, hand-maintained copy (v0.1.5 shipped a drift
# where a correct install was reported as five stale packages).
LOCK_FILE="$REPO_ROOT/requirements-core.lock"
lock_pins() {
  awk -F'==' '/^[A-Za-z0-9_.-]+==[0-9]/ {sub(/[[:space:]]*#.*/, "", $2); print $1, $2}' \
    "$LOCK_FILE" 2>/dev/null
}

echo "-- core --"
check_cmd pdftotext 1 "brew install poppler / apt install poppler-utils"
if [ -f "$LOCK_FILE" ]; then
  while read -r pkg ver; do
    [ -n "$pkg" ] || continue
    check_pkg "$pkg" 1 "$ver"
  done < <(lock_pins)
else
  row "requirements-core.lock" "MISSING" "仓库文件缺失；重新 clone 或 git pull"
  missing=$((missing + 1))
fi
check_cmd mineru-doc 1 "安装本仓库 wrappers 到 ~/.local/bin"
check_cmd liteparse-doc 1 "安装本仓库 wrappers 到 ~/.local/bin"
if command -v liteparse-doc >/dev/null 2>&1; then
  if liteparse-doc --help >/dev/null 2>&1; then
    row "liteparse-doc --help" "OK" "本仓库封装（支持 --help）"
  else
    row "liteparse-doc --help" "WARN" "旧封装（--help 被当文件名）；跑 install.sh 更新"
    warn=$((warn + 1))
  fi
fi

echo
echo "-- extra (optional) --"
check_cmd paddleocr 0 "pip install paddleocr paddlepaddle"
check_cmd marker_single 0 "pip install marker-pdf"
check_cmd olmocr 0 "pip install olmocr"
check_cmd tesseract 0 "brew install tesseract tesseract-lang"
check_cmd qpdf 0 "brew install qpdf"
check_pkg pypdf 0
check_pkg pdfminer.six 0
check_pkg camelot 0

echo
echo "-- tesseract languages --"
if command -v tesseract >/dev/null 2>&1; then
  langs="$(tesseract --list-langs 2>/dev/null | tr '\n' ' ')"
  for l in chi_sim chi_tra eng; do
    case " $langs " in
      *" $l "*) row "tesseract:$l" "OK" "installed" ;;
      *) row "tesseract:$l" "MISSING" "brew install tesseract-lang" ;;
    esac
  done
else
  row "tesseract" "optional" "未安装"
fi

echo
echo "-- mineru models --"
if [ -d "$HOME/.mineru/models" ]; then
  row "~/.mineru/models" "OK" "$(du -sh "$HOME/.mineru/models" 2>/dev/null | awk '{print $1}')"
else
  row "~/.mineru/models" "MISSING" "首次运行 mineru 会下载（约 860MB）"
fi

echo
echo "-- workspace junk --"
if [ -d "$PWD/blobs" ] || [ -f "$PWD/.mineru-service.lock" ]; then
  row "MinerU CWD junk" "WARN" "当前目录有 blobs/ 或锁文件；删掉，并在 ~/.mineru 里启动服务"
  warn=$((warn + 1))
else
  row "MinerU CWD junk" "OK" "无 blobs/ 或锁文件"
  ok=$((ok + 1))
fi

echo
echo "-- skill conflicts and drift --"
realpath_py() { python3 -c 'import os,sys; print(os.path.realpath(sys.argv[1]))' "$1"; }
skill_version() { sed -n 's/^version:[[:space:]]*//p' "$1" 2>/dev/null | head -1; }

repo_skill_dir="$REPO_ROOT/skills/docarbiter"
repo_skill_file="$repo_skill_dir/SKILL.md"
repo_version="$(skill_version "$repo_skill_file")"

skill_entries=()
# registry.json is the source of truth for skill directories and labels.
while IFS=$'\t' read -r id entry_label rel shape status; do
  [ "$status" = "not-scanned" ] && continue
  d="$HOME/$rel"
  [ -d "$d" ] && skill_entries+=("$entry_label|$d")
done < <(python3 -I "$REPO_ROOT/scripts/harness_registry.py" --format tsv --scanned)

if [ ${#skill_entries[@]} -eq 0 ]; then
  row "skills" "none" "未找到 harness 技能目录"
else
  routers=""
  for entry in "${skill_entries[@]}"; do
    label="${entry%%|*}"
    d="${entry#*|}"
    found=""
    for name in docarbiter doc-extract; do
      [ -f "$d/$name/SKILL.md" ] && found="$found $name"
    done
    if [ -n "$found" ]; then
      row "$label" "router" "$found"
      case "$found" in *docarbiter*) routers="$routers docarbiter" ;; esac
      case "$found" in *doc-extract*) routers="$routers doc-extract" ;; esac
    else
      row "$label" "ok" "无路由器"
    fi

    # Shape + source + version drift for the installed docarbiter copy.
    target="$d/docarbiter"
    target_file="$target/SKILL.md"
    if [ -e "$target_file" ]; then
      shape="unknown"
      same="unknown"
      if [ -L "$target" ]; then
        shape="dir-symlink"
        if [ "$(realpath_py "$target")" = "$(realpath_py "$repo_skill_dir")" ]; then same="yes"; else same="no"; fi
      elif [ -L "$target_file" ]; then
        shape="file-symlink"
        if [ "$(realpath_py "$target_file")" = "$(realpath_py "$repo_skill_file")" ]; then same="yes"; else same="no"; fi
      elif [ -f "$target_file" ]; then
        shape="real-copy"
        if cmp -s "$target_file" "$repo_skill_file"; then same="yes"; else same="no"; fi
      fi
      target_version="$(skill_version "$target_file")"
      content_same="no"
      cmp -s "$target_file" "$repo_skill_file" && content_same="yes"
      drift="OK"
      if [ -z "$target_version" ] && [ "$shape" = "real-copy" ]; then
        drift="DRIFT"
      elif [ -n "$target_version" ] && [ -n "$repo_version" ] && [ "$target_version" != "$repo_version" ]; then
        drift="STALE"
      elif [ "$same" != "yes" ] && [ "$content_same" != "yes" ]; then
        # Another clone (or a copy) whose content differs from this checkout.
        drift="DIFFERS"
      elif [ "$same" != "yes" ]; then
        # A different clone of the same project with identical content.
        drift="OTHER-CLONE"
      fi
      row "$label:docarbiter" "$drift" "shape=$shape same_source=$same content_same=$content_same version=${target_version:-?} repo=${repo_version:-?}"
      case "$drift" in STALE|DRIFT|DIFFERS) warn=$((warn + 1)) ;; esac
    fi

    # Catalog budget: harnesses may hide or shorten descriptions above a budget.
    # Two counts matter: top-level skills (<dir>/<name>/SKILL.md) and every
    # SKILL.md under the root, because nested skill repositories are discovered
    # too. Budget pressure follows the recursive count, so that is what we judge.
    top_skills="$(find -L "$d" -maxdepth 2 -name SKILL.md 2>/dev/null | wc -l | tr -d ' ')"
    rec_skills="$(find -L "$d" -name SKILL.md 2>/dev/null | wc -l | tr -d ' ')"
    if [ "$rec_skills" -gt "$CATALOG_BUDGET" ]; then
      contributors="$(find -L "$d" -name SKILL.md 2>/dev/null \
        | awk -v p="$d/" '{s=substr($0, length(p)+1); n=split(s, a, "/"); if (n > 2) print a[1]}' \
        | sort | uniq -c | awk '$1 > 1' | sort -rn | head -3 \
        | awk '{printf "%s%s: %s", sep, $2, $1; sep=", "}')"
      detail="top=$top_skills recursive=$rec_skills; catalog budget may hide/shorten descriptions"
      [ -n "$contributors" ] && detail="$detail (top nested: $contributors)"
      row "$label:catalog" "WARN" "$detail"
      warn=$((warn + 1))
    else
      row "$label:catalog" "OK" "top=$top_skills recursive=$rec_skills discoverable skills"
    fi

    if [ "$CHECK_CONFLICTS" = "1" ]; then
      for t in mineru liteparse docling markitdown rapidocr ocrmypdf pdfplumber pdftotext paddleocr marker unstructured olmocr; do
        if [ -f "$d/$t/SKILL.md" ] && [ -f "$d/docarbiter/SKILL.md" ]; then
          row "conflict:$t" "WARN" "$d 同时有工具技能与 docarbiter；--profile full 下属预期"
          warn=$((warn + 1))
        fi
      done
    fi
  done
  if printf '%s' "$routers" | grep -q docarbiter && printf '%s' "$routers" | grep -q doc-extract; then
    row "dual-router" "WARN" "docarbiter 与旧 doc-extract 同时存在；建议只保留一个"
    warn=$((warn + 1))
  elif printf '%s' "$routers" | grep -q doc-extract; then
    row "legacy-router" "note" "检测到旧 doc-extract；安装 docarbiter 后建议移除旧的"
  fi
fi

if [ "$CHECK_UPSTREAM" = "1" ]; then
  echo
  echo "-- upstream (network) --"
  # Reuse the probe instead of hardcoding "N minors behind" here, which would
  # go stale the same way the old version expectations did.
  if upstream_out="$(python3 -I "$REPO_ROOT/scripts/check_updates.py" --no-github 2>&1)"; then
    printf '%s\n' "$upstream_out" | grep -E "pinned-behind|env-drift|not-installed" \
      | while IFS= read -r line; do row "upstream" "note" "$line"; done
    if ! printf '%s\n' "$upstream_out" | grep -qE "pinned-behind|env-drift|not-installed"; then
      row "upstream" "OK" "与上游一致"
    fi
  else
    row "upstream" "WARN" "check_updates.py 失败；稍后重试或直接运行它"
    warn=$((warn + 1))
  fi
fi

echo
echo "summary: ok=$ok missing=$missing optional=$warn"
if [ "$missing" -gt 0 ]; then
  echo "结论: core 不完整。先跑 ./scripts/install.sh --profile core"
  exit 1
fi
echo "结论: core 完整。"
exit 0
