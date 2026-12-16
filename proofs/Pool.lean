import Std

namespace OpenIntelligence

structure Head where
  epoch : Nat
  root : Nat
  admin : Nat → Prop
  active : Nat → Prop
  banned : Nat → Prop

-- The predicates below abstract successful signature and digest checks.
-- Keys are modeled by distinct numbers, not secret byte strings.
def Step (a b : Head) (issuer : Nat) : Prop :=
  b.epoch = a.epoch + 1 ∧ b.root = a.root ∧
  (issuer = a.root ∨ a.admin issuer) ∧
  (∀ k, a.banned k → b.banned k) ∧
  (∀ k, b.banned k → ¬b.active k)

theorem strictEpoch {a b : Head} {s : Nat} (h : Step a b s) : a.epoch < b.epoch := by
  rw [h.1]
  exact Nat.lt_succ_self _

theorem priorAuthority {a b : Head} {s : Nat} (h : Step a b s)
    (hr : s ≠ a.root) : a.admin s := h.2.2.1.resolve_left hr

theorem staysRevoked {a b c : Head} {x y k : Nat} (one : Step a b x)
    (two : Step b c y) (banned : a.banned k) : ¬c.active k :=
  two.2.2.2.2 k (two.2.2.2.1 k (one.2.2.2.1 k banned))

def egress (custom overflow opted consent clean firewall : Bool) : Bool :=
  opted && consent && firewall && (!custom || overflow) && clean

theorem privateStaysPrivate (o c t f : Bool) : egress true false o c t f = false := by
  cases o <;> cases c <;> cases t <;> cases f <;> rfl

theorem consentIsNecessary (a b c d e : Bool) : egress a b c false d e = false := by
  cases c <;> rfl

theorem wireBound (co members bans : Nat)
    (admitted : 188 + co*32 + members*40 + bans*32 ≤ 65536) :
    60 + co*32 + members*40 + bans*32 + 32 + 32 ≤ 65504 := by omega

#print axioms strictEpoch
#print axioms priorAuthority
#print axioms staysRevoked
#print axioms privateStaysPrivate
#print axioms consentIsNecessary
#print axioms wireBound
end OpenIntelligence
