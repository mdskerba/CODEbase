# DPIA screening decision

> Draft for DPO review. Not legal advice.

The PRD asks for this explicitly: "a members-only directory of a few thousand
people with no profiling and no special categories most likely does not require
a full DPIA, but **document the screening decision rather than skipping it
silently**."

This is that document. The conclusion is provisional and the DPO decides.

## Screening against Art. 35(3) and the Berlin authority's list

| Trigger | Applies? | Reasoning |
|---|---|---|
| Systematic and extensive **automated evaluation** producing legal or similarly significant effects (Art. 35(3)(a)) | **No** | No scoring, ranking of people against each other, profiling or automated decision-making about individuals. Search ranking orders results by text relevance and profile freshness; it produces no assessment of a person and no consequence for them. |
| Large-scale processing of **special categories** (Art. 35(3)(b)) | **No** | None collected. Pronouns are optional free text, deliberately not enumerated. |
| Systematic **monitoring of a publicly accessible area** (Art. 35(3)(c)) | **No** | Not applicable. |
| **Large scale** processing | **No** | Expected population is the low thousands (CODE had roughly 457 enrolled students in WS 2024/25 plus alumni). Not large scale in the Art. 29 WP248 sense — limited data subjects, limited geography, limited data. |
| **Matching or combining** datasets | **No** | No enrolment feed is connected (OQ-3 unresolved), no external enrichment, no third-party data. Everything is self-declared. |
| Data concerning **vulnerable data subjects** | **Partly** | Students stand in a relationship of some dependency on the institution. Mitigated by making participation entirely voluntary, keeping enrolment separate from membership, and making erasure self-service. |
| **Innovative use** of technology | **No** | Ordinary web application. |
| Processing that **prevents data subjects from exercising a right** | **No** | The opposite: Art. 15 and Art. 17 are both self-service by design, specifically so that exercising them does not require asking an administrator. |

**Count of triggers met: one, partially.** European Data Protection Board
guidance generally treats two or more as indicating a DPIA is required.

## Provisional conclusion

A full DPIA is **probably not required**. The processing is voluntary,
consent-based, small in scale, involves no special categories, no profiling and
no automated decisions, and the rights most likely to be exercised are
self-service.

## Residual risks identified anyway, and what was done about them

Screening out of a DPIA is not the same as having no risks. These were
identified during design and addressed:

| Risk | Mitigation |
|---|---|
| A member believes a field is hidden while it remains discoverable by searching for its contents | Search documents are partitioned by visibility; hidden fields are absent from the index a viewer queries, not merely absent from the rendered page |
| The directory becomes a spam surface once addresses are visible | Addresses are never displayed. A rate-limited one-way relay carries messages, and the recipient chooses whether to disclose their own address by replying |
| Membership itself is disclosed to outsiders | Requesting a sign-in link gives an identical response for a known and an unknown address, so the endpoint is not a membership oracle |
| Status ("left without graduating") is a sensitive fact about a person | Status display is independently suppressible, separately from field visibility |
| A moderator conceals their own actions | Audit log immutable at the database level; the only permitted change is severing the link to an erased actor, and content changes are still rejected |
| Instrumentation quietly becomes a way to retain data after erasure | Events are detached from the person on erasure rather than kept; a spec asserts nothing identifying survives |
| Data leaves the EU through an unnoticed dependency | No third-party analytics, no CDN, no external fonts, no map tile server, no geocoding API. See `processors.md` |

## Re-screening: investor ratings (2026-08-05)

The review list below required this, and it is the closest the application has
come to needing a full DPIA. Recorded here rather than decided informally.

**What was proposed.** Members rate their experience of dealing with investors.

**What would have triggered a DPIA, and was not built.** Rating individual
investors. Named partners and solo angels are identified natural persons who are
not members, have not consented and cannot be asked to. That version would have:

- removed the only legal basis this application uses, leaving legitimate
  interest and an obligatory balancing test;
- created an Art. 14 duty to notify every rated individual, and Art. 15/16/17/21
  duties towards people with no account through which to exercise them;
- met Art. 35(3)(a)'s "systematic and extensive evaluation of personal aspects";
- and fallen among the *Bewertungsportale* the DSK's list treats as
  DPIA-requiring — which matters, because the supervisory authority named at the
  top of this document is the Berlin one.

**What was built instead.** Ratings attach only to firms. A legal person is
outside the material scope of the GDPR (Recital 14), so none of the above
arises. This is enforced by a composite foreign key from `investor_ratings` to
`(investors.id, investors.rateable)` rather than by application code, because
the distinction is the entire argument and should not depend on a controller
remembering it.

**Re-screening against the same table.**

| Trigger | Applies? | Reasoning |
|---|---|---|
| Systematic and extensive **automated evaluation** (Art. 35(3)(a)) | **No** | Scores are aggregated, but the subject of every score is a legal person. No natural person is evaluated, ranked or scored. The author of a rating is identified, not assessed. |
| **Special categories** | **No** | Unchanged. |
| **Large scale** | **No** | Unchanged, and this feature is a subset of an already-small population. |
| **Matching or combining** datasets | **No** | The investor list is typed by hand and seeded from public company facts. No enrichment provider, no external database. |
| **Vulnerable data subjects** | **Partly** | Unchanged from the directory finding, and no worse: participation is a second, separate opt-in that is only ever offered to somebody actively choosing to write a rating. |
| Processing that **prevents a data subject from exercising a right** | **No** | Ratings appear in the Art. 15 export and are deleted on Art. 17 erasure. |

**Count of triggers met: one, partially.** The provisional conclusion above is
unchanged.

**Residual risks specific to this feature.**

| Risk | Mitigation |
|---|---|
| Free text names an individual partner, making that passage personal data about a person with no account and no right of reply | Guidance in the composing form at the moment of writing; the existing report route, open to any member; moderator takedown requiring a stated reason and writing an immutable audit entry. Automated name detection was considered and rejected as unreliable in both directions |
| A single hostile rating reads as a firm's reputation | No aggregate of any kind is computed or transmitted below three published ratings. Individual accounts are shown attributed, which is what they are |
| A member's rating outlives their account in a form that still identifies them | Ratings are deleted on erasure rather than anonymised. Anonymising free text that describes the author's own project would not anonymise it |
| A rated firm never learns an entry exists | Unresolved by design, and the honest position: the application is behind authentication and there is no route by which a non-member is notified. The contact address in the privacy notice is the only channel. **This is the point the DPO should look at first.** |
| Ballot stuffing distorts an average | One rating per member per firm, enforced by a unique index |

## Review

To be revisited if any of these change:

- an enrolment data feed is connected (OQ-3),
- a public profile layer is introduced (NG5, P2-6),
- endorsements or vouching between members are added (P2-5),
- **investor ratings are ever extended to individual investors** — this reopens
  every question in the re-screening above and needs a full DPIA, not a note, or
- the population grows substantially beyond a single university.
