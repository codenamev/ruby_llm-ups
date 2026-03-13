<!-- ClaudeMemory v0.6.0 -->
# ClaudeMemory

This project has ClaudeMemory enabled for both project-specific and global knowledge.

## Memory-First Workflow

**IMPORTANT: Check memory BEFORE reading files or exploring code.**

### Workflow Pattern

1. **Query memory first**: `memory.recall "<topic>"` or use shortcuts
2. **Review results**: Understand existing knowledge and decisions
3. **Explore if needed**: Use Read/Grep only if memory is insufficient
4. **Combine context**: Merge recalled facts with code exploration

### Specialized Shortcuts

- `memory.decisions` - Project decisions (ALWAYS check before implementing)
- `memory.conventions` - Global coding preferences
- `memory.architecture` - Framework choices and patterns
- `memory.conflicts` - Contradictions that need resolution

### Scope Awareness

- **Project facts**: Apply only to this project (e.g., "uses PostgreSQL")
- **Global facts**: Apply everywhere (e.g., "prefers 4-space tabs")
- Use `scope: "project"` or `scope: "global"` to filter queries

### When Memory Helps Most

- "Where is X handled?" → `memory.recall "X handling"`
- "How do we do Y?" → `memory.recall "Y pattern"`
- "Why did we choose Z?" → `memory.decisions`
- Before writing code → `memory.conventions`

See published snapshot: `.claude/rules/claude_memory.generated.md`
