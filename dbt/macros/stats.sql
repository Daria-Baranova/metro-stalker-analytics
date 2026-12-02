{% macro share(x, n) -%}
    ({{ x }})::numeric / nullif({{ n }}, 0)
{%- endmacro %}


{# Wilson score interval: точніший за Wald на малих групах і біля 0% / 100% #}
{% macro ci_bound(x, n, sign) -%}
    (
        ({{ x }}) + {{ var('z_95') }} * {{ var('z_95') }} / 2.0
        {{ sign }} {{ var('z_95') }} * sqrt(
            ({{ x }}) * (({{ n }}) - ({{ x }}))::numeric / nullif({{ n }}, 0)
            + {{ var('z_95') }} * {{ var('z_95') }} / 4.0
        )
    ) / nullif(({{ n }}) + {{ var('z_95') }} * {{ var('z_95') }}, 0)
{%- endmacro %}


{% macro ci_low(x, n) -%}
    {{ ci_bound(x, n, '-') }}
{%- endmacro %}


{% macro ci_high(x, n) -%}
    {{ ci_bound(x, n, '+') }}
{%- endmacro %}


{% macro z_two_prop(x1, n1, x2, n2) -%}
    {%- set pooled = share(x1 ~ ' + ' ~ x2, n1 ~ ' + ' ~ n2) -%}
    ({{ share(x1, n1) }} - {{ share(x2, n2) }})
    / nullif(sqrt(
        {{ pooled }} * (1 - {{ pooled }})
        * (1.0 / nullif({{ n1 }}, 0) + 1.0 / nullif({{ n2 }}, 0))
    ), 0)
{%- endmacro %}


{% macro lift_ci_bound(x1, n1, x2, n2, sign) -%}
    exp(
        ln(nullif({{ share(x1, n1) }} / nullif({{ share(x2, n2) }}, 0), 0))
        {{ sign }} {{ var('z_95') }} * sqrt(
            (1 - {{ share(x1, n1) }}) / nullif({{ x1 }}, 0)
            + (1 - {{ share(x2, n2) }}) / nullif({{ x2 }}, 0)
        )
    )
{%- endmacro %}


{% macro p_value(z) -%}
    erfc(abs({{ z }})::float / sqrt(2))
{%- endmacro %}


{# Newcombe (hybrid score): різниця часток через межі Wilson обох груп #}
{% macro diff_ci_bound(x1, n1, x2, n2, sign) -%}
    {%- set p1 = share(x1, n1) -%}
    {%- set p2 = share(x2, n2) -%}
    {%- if sign == '-' -%}
    ({{ p1 }} - {{ p2 }}) - sqrt(
        power({{ p1 }} - ({{ ci_low(x1, n1) }}), 2)
        + power(({{ ci_high(x2, n2) }}) - {{ p2 }}, 2)
    )
    {%- else -%}
    ({{ p1 }} - {{ p2 }}) + sqrt(
        power(({{ ci_high(x1, n1) }}) - {{ p1 }}, 2)
        + power({{ p2 }} - ({{ ci_low(x2, n2) }}), 2)
    )
    {%- endif -%}
{%- endmacro %}