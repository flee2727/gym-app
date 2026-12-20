# Edge Functions

## meal-analysis

Deploy the member-owned meal nutrition estimate function:

```bash
supabase functions deploy meal-analysis
supabase secrets set AI_API_KEY='your-server-side-provider-key'
# Optional:
supabase secrets set AI_MODEL='gpt-4o-mini'
```

The function validates the caller's Supabase session and checks that the meal
is visible to that member before sending its description to the AI provider.
The provider key and service-role key remain server-side. Estimates are
informational only and are not medical or treatment advice.
