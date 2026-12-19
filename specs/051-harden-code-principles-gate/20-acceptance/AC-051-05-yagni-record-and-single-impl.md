# AC-051-05: Java record exemption and YAGNI single-implementation interface

## AC-051-17 — Java record declarations with empty bodies do not trigger empty-method-body
Given a directory containing a Java file with `public record InvoiceDto(String id, int amount) {}` and `record Tag(String name) { }`
When `scripts/check-code-principles.sh --gates yagni` runs on that directory
Then no `Empty method body (java)` finding is emitted
And the command exits with status 0

## AC-051-18 — Genuine Java empty method body still warns
Given a directory containing a Java class with `public void nothing() { }`
When `scripts/check-code-principles.sh --gates yagni` runs on that directory
Then `Empty method body (java)` is emitted as `WARN`
And the command exits with status 0

## AC-051-19 — Single-implementation hexagonal port interface stays WARN
Given a directory containing `public interface ErpPort { void sync(); }` and one adapter `public class SapErpAdapter implements ErpPort { public void sync() { System.out.println("ok"); } }`
When `scripts/check-code-principles.sh --gates yagni` runs on that directory
Then `YAGNI: interface ErpPort has exactly one implementation` is emitted as `WARN` and not `FAIL`
And the command exits with status 0
