import { TextInput } from '@mantine/core'

/** The details every pantry has, used for sign-up and for editing them later. */
export default function PantryFields({ pantry = {} }) {
  return (
    <>
      <TextInput name="name" label="Pantry name" defaultValue={pantry.name} maxLength={200} required />
      <TextInput
        name="address"
        label="Full address"
        description="Include the city, state and ZIP so people nearby can find you."
        placeholder="123 Main Street, Princeton, NJ 08540"
        defaultValue={pantry.address}
        pattern=".*\d{5}.*"
        title="Include the city, state and 5-digit ZIP code"
        maxLength={300}
        autoComplete="street-address"
        required
      />
      <TextInput name="email" type="email" label="Email" defaultValue={pantry.email} maxLength={200} autoComplete="email" required />
      <TextInput name="phone_number" type="tel" label="Phone number" defaultValue={pantry.phone_number} maxLength={40} autoComplete="tel" required />
      <TextInput
        name="website"
        type="url"
        label="Website (optional)"
        placeholder="https://"
        defaultValue={pantry.website}
        maxLength={300}
        autoComplete="url"
      />
    </>
  )
}
