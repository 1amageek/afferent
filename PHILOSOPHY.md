# Philosophy

Afferent is a four-type contract. The shape of those four types is the
result of a small number of deliberate choices, and this document
records why each choice was made.

## 1. The word

> *afferent* — Latin **ad-** ("toward") + **ferre** ("to carry"):
> *carrying toward*.

In neuroanatomy, an **afferent neuron** carries a signal **toward the
central nervous system**. Its counterpart, an **efferent neuron**,
carries a signal **away from the CNS toward an effector** (a muscle, a
gland).

The package keeps the directionality of the original word: it is the
inbound side. There is no "Efferent" type here, because motor command
is a different domain with different invariants and belongs in a
different package.

## 2. The biological metaphor

```
                   external world
                  (sensors, mailboxes,
                   webhooks, …)
                          │
                          │  afferent
                          ▼
       ┌─────────────────────────────────────┐
       │                                     │
       ▼                                     ▼
┌─────────────┐                       ┌─────────────┐
│ cerebellum  │                       │   cortex    │
│  (reflex)   │                       │ (interpret) │
└─────────────┘                       └─────────────┘
```

A peripheral signal in a vertebrate body does not travel a single
linear path. The same afferent volley reaches **two destinations in
parallel**:

- the **cerebellum / brainstem**, which produces a fast, low-level
  reflexive response without conscious interpretation;
- the **cortex**, which can interpret the signal symbolically, name
  it, and decide on an action.

There is no central scheduler choosing one destination over the
other. The signal simply goes to both.

Afferent the package preserves this property. A `Stimulus` is not
*routed* by the package — it is *delivered to whichever receivers can
accept it*. A reflex consumer (low-latency, no language) and a
language-model consumer (high-level, symbolic) can subscribe to the
same source and each will receive the stimulus in its own time.

## 3. Why a contract, not a bus

A common alternative would be an event bus: a global broker through
which all stimuli flow, with publishers, subscribers, topics, and a
delivery policy. Afferent is **not** that.

| Event bus | Afferent |
|---|---|
| Centralised broker | No central object |
| Topics, subscriptions | A receiver declares its capability |
| Delivery policy in the bus | Delivery is a function call |
| State (queue, retries) | No state |
| Hidden routing | Routing is the consumer's responsibility |

The reason is biological: a synapse is not a topic. A receptor either
binds a ligand or it doesn't. The capability of the receiver is the
fundamental selector. By making `acceptedMediaTypes` part of the
`Triggerable` protocol, the package lifts that biological invariant
into the type system: you cannot deliver a stimulus to a receiver
whose vocabulary does not contain it without the receiver explicitly
rejecting it.

## 4. The four invariants

The README lists four invariants. Each is a deliberate choice grounded
in a biological observation.

### 4.1 No silent fallback

> A `mediaType` outside `acceptedMediaTypes` must raise
> `AfferentError.mediaTypeNotAccepted`.

A chemoreceptor cannot pretend to be a thermoreceptor. A
mismatch — wrong receptor for the signal — is a real condition that
the rest of the system needs to know about. Silently accepting an
unsupported `mediaType` would hide a genuine routing problem and let
incorrect interpretations propagate.

The contract therefore requires explicit refusal. The caller can
choose to convert, reroute, or discard; what the caller cannot do is
remain unaware.

### 4.2 Open vocabulary

> `mediaType` is a free-form string; domain-specific values such as
> `application/x-tactile-grid` are first-class.

The "five senses" taxonomy is folk biology. Modern sensory science
recognises at least nine modalities (vision, audition, somatosensation,
gustation, olfaction, proprioception, thermoception, nociception, the
vestibular sense), and the boundary keeps moving as new receptor
families are described.

Hard-coding a closed enum of modalities would lock the package to
today's understanding. Treating `mediaType` as an open string means a
new modality — an upcoming tactile array, a chemical signature, an
internal-state telemetry channel — can be added without changing this
package.

### 4.3 No state model

> Afferent does not represent wakefulness, queues, or schedules.

A peripheral neuron does not buffer. It fires or it doesn't. Buffering,
deferring, scheduling, and waking up the recipient are properties of
the **post-synaptic** system: of whoever is receiving and how they have
arranged their own attention.

Putting state into the trigger contract would force every implementer
to negotiate that state, even when the receiver is a stateless function
call. By keeping the contract stateless, we let stateful receivers
add what they need internally and let stateless receivers stay
stateless.

### 4.4 No coordination semantics

> Salience, intent, role, and evidence are not part of Afferent.

These belong to the cooperative coordination layer above (in this
project, that layer is **Symbio**). They presuppose interpretation:
*how urgent is this?* requires having understood what *this* is. A
trigger is delivered before that understanding has occurred, so the
trigger contract must not pretend to know.

## 5. What Afferent deliberately is not

| Not | Reason |
|---|---|
| An event bus | No central broker; capability matching replaces topics |
| A message queue | No queue; the post-synaptic system manages its own buffering |
| A pub/sub fabric | No subscription registry; routing is the consumer's job |
| A daemon | The contract does not run; only its implementations do |
| A state machine | No wakeful/idle state; no priority lanes |
| A schema validator | `data` is opaque bytes; meaning lives in the receiver |
| A coordination protocol | Salience and intent live above this layer |

Each "not" is a feature, not an omission. The package becomes useful
because it stays small.

## 6. Composition

Because the contract is small, it composes freely.

```
        ┌───────────────┐  ┌───────────────┐  ┌──────────┐
        │ MailboxSource │  │ CameraSource  │  │ Webhook  │   StimulusSource
        └───────┬───────┘  └───────┬───────┘  └────┬─────┘
                │  Stimulus        │                │
                └──────────────────┴────────────────┘
                              │
                       AsyncStream.merge
                              │
                              ▼
                    ┌──────────────────┐
                    │  consumer (glue) │  matches Stimulus.mediaType
                    │                  │  against acceptedMediaTypes
                    └─────────┬────────┘
                              │
              ┌───────────────┼────────────────┐
              ▼               ▼                ▼
       ┌────────────┐  ┌──────────────┐  ┌──────────┐    Triggerable
       │ ClaudeCode │  │ ReflexLayer  │  │ LogStore │
       └────────────┘  └──────────────┘  └──────────┘
```

Nothing in this picture is part of the package. The package only
defines `Stimulus`, `StimulusSource`, `Triggerable`, and one error
case. Everything else — the merge, the matching loop, the glue — is
ordinary Swift.

That is the point. A small contract makes the surrounding system
buildable in any way the consumer needs.

## 7. Sister projects and naming

The package belongs to a small family whose names share a deliberate
classical-language origin:

| Name | Root | Layer |
|---|---|---|
| **Afferent** | Latin *afferre*, *to carry toward* | inbound trigger contract (this package) |
| **Symbio** | Greek *syn-bios*, *living together* | cooperative coordination above the trigger layer |
| **Sentient** | Latin *sentire*, *to feel through senses* | research project for a foundation model that interprets non-visual modalities |

The naming is not decorative. It marks layered responsibilities:
sensing (Sentient), receiving the sensed signal (Afferent), agreeing
on what to do about it (Symbio).

## 8. Eightfold-consciousness mapping (optional)

For readers who prefer the classical Yogācāra eight-consciousness
framing used in some of this project's documentation:

| Consciousness | Layer |
|---|---|
| 前五識 (the five sense consciousnesses) | interpretation of afferent signals — sentient |
| 第六意識 (mental consciousness) | reasoning — sentient |
| 第七末那識 (manas, intent arbitration) | reflex / stabilization — unconscious |
| 第八阿頼耶識 (storehouse) | persistent memory — out of scope here |

Afferent is the **substrate** that all of these read from. It is not
itself any of them.

## 9. Stability promise

While the package version is `0.x`, signatures may change. After
`1.0`:

- The four types and their member signatures are frozen.
- New error cases may be added.
- New protocols (e.g. an efferent-side counterpart) may be added in
  separate modules; existing protocols will not change in shape.

The intent is that anyone who builds a `StimulusSource` or
`Triggerable` against `1.0` should be able to keep using it without
adaptation through subsequent minor releases.
