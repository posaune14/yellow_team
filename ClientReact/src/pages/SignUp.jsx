import { Link } from 'react-router-dom'
import { Anchor, PasswordInput, Text, TextInput } from '@mantine/core'
import AuthPage from '../components/AuthPage'
import PantryFields from '../components/PantryFields'

function checkPasswords({ confirm, ...values }) {
  if (values.password !== confirm) throw new Error("The two passwords don't match")
  return values
}

export default function SignUp() {
  return (
    <AuthPage
      title="Add your pantry"
      submitLabel="Create account"
      path="/pantry/create"
      prepare={checkPasswords}
      footer={<Text>Already have an account? <Anchor component={Link} to="/signin" fw={700}>Sign in</Anchor></Text>}
    >
      <PantryFields />
      <TextInput name="username" label="Username" maxLength={60} autoComplete="username" autoCapitalize="none" required />
      <PasswordInput name="password" label="Password" description="At least 8 characters" minLength={8} autoComplete="new-password" required />
      <PasswordInput name="confirm" label="Confirm password" minLength={8} autoComplete="new-password" required />
    </AuthPage>
  )
}
