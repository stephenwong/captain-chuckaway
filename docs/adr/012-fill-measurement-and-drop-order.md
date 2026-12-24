# ADR 012: Fill Measurement and the Order a Drop Is Resolved

## Status

Superseded by ADR-017

## Date

2026-12-24

## Context

Crushing depends on how full each layer is, and that check must be accurate, fast on a phone, and testable without physics. The steps after a drop must also never overlap.

Options considered for fill: a grid of points checked by our own geometry, the same grid checked by the physics engine, or estimates from object positions.

## Decision

- **Fill:** Check 16 × 16 points at four heights in each layer against each object's flat sides, once per settle and once before a drop. Only visit points inside an object's bounding box.
- **Crush point:** Crush a layer that is at least 50% full *(tune)*.
- **What gets crushed:** Every object whose real centre of mass is in a full layer.
- **Order after a drop:**
  1. The piece falls to its outline and lands (ADR 011, guided fall).
  2. Wait until everything is nearly still, or 2 seconds after landing.
  3. Crush all full layers together after a short pause, then go back to step 2 with the next chain step.
  4. End the chain, then check for overflow, waiting up to 5 seconds for junk moving above the rim.
  5. Bring in the next piece.
- **Full layer with nothing centred in it:** Treat it as not full, so a turn can never loop for ever.

## Rationale

- **Our own geometry:** The rules take plain data, so they can be tested exactly.
- **Accurate enough:** The worst error against a much denser grid was 3.4 points, against a limit of 5.
- **Fast enough:** On a Samsung Galaxy S25, a check took 14 ms at most across two runs filled to the rim, at about 120 frames per second.
- **50%, not 65%:** The fullest layer the user packed by hand reached 58%.
- **Centre of mass:** The middle of a wedge's bounding box can lie on the floor, which once ended runs by mistake.

## Consequences

- **Slower phones:** A 14 ms check already takes most of a frame at 60 per second, so a cheaper phone could stutter once per settle. Spread it over several frames if that shows.
- **Fusing in Stage 2:** Fusing goes between steps 2 and 3 and will need a new ADR.
- **Chains are unproven:** None had happened in play when this was accepted.
