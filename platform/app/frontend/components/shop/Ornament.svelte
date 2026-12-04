<script lang="ts">
  // The landing's line-and-diamonds ornament (OrnamentNav), in the current colour. `flip` points it the other way,
  // for the right-hand side of a label.
  let { flip = false, class: className = '' }: { flip?: boolean; class?: string } = $props()
</script>

<svg
  class={['shrink-0', flip && '-scale-x-100', className]}
  viewBox="0 0 202 43"
  fill="none"
  aria-hidden="true"
>
  <g stroke="currentColor" vector-effect="non-scaling-stroke">
    <rect
      x="0.821599"
      width="36.2118"
      height="36.2118"
      transform="matrix(0.821599 -0.570066 0.821599 0.570066 106.147 21.6816)"
      vector-effect="non-scaling-stroke"
    />
    <rect
      x="0.821599"
      width="36.2118"
      height="36.2118"
      transform="matrix(0.821599 -0.570066 0.821599 0.570066 122.002 21.6816)"
      vector-effect="non-scaling-stroke"
    />
    <line y1="20.5" x2="71.5" y2="20.5" vector-effect="non-scaling-stroke" />
    <line x1="88.7" y1="20.5" x2="106" y2="20.5" vector-effect="non-scaling-stroke" />
    <line x1="182" y1="21" x2="202" y2="21" vector-effect="non-scaling-stroke" />
    <rect
      x="71.4923"
      y="21.2132"
      width="12.1802"
      height="12.1802"
      transform="rotate(-45 71.4923 21.2132)"
      vector-effect="non-scaling-stroke"
    />
  </g>
</svg>
