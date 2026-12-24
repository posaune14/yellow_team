import { Link } from 'react-router-dom'
import { Anchor, PasswordInput, Text, TextInput } from '@mantine/core'
import AuthPage from '../components/AuthPage'

export default function SignIn() {
  return (
    <AuthPage
      title="Pantry sign in"
      submitLabel="Sign in"
      path="/pantry/login"
      footer={<Text>New to PantryLink? <Anchor component={Link} to="/signup" fw={700}>Add your pantry</Anchor></Text>}
    >
      <TextInput name="username" label="Username" size="md" autoComplete="username" autoCapitalize="none" required />
      <PasswordInput name="password" label="Password" size="md" autoComplete="current-password" required />
    </AuthPage>
  )
}
